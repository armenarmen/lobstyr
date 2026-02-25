class LlmClient::OpenAi
  MAX_TOKENS = 4096

  def chat(model_id:, system: nil, messages:, tools: nil, config: {}, stream: nil)
    client = build_client

    params = {
      model: model_id,
      max_tokens: config[:max_tokens] || MAX_TOKENS,
      messages: build_messages(system, messages)
    }
    params[:tools] = format_tools(tools) if tools.present?

    response = client.chat(parameters: params)
    normalize_response(response)
  end

  private

  def build_client
    api_key = provider_config[:api_key]
    raise LlmClient::ConfigurationError, "OpenAI API key not configured" if api_key.blank?

    ::OpenAI::Client.new(access_token: api_key)
  end

  def provider_config
    Rails.application.config.lobstyr.dig(:providers, :openai) || {}
  end

  def build_messages(system, messages)
    result = []
    result << { role: "system", content: system } if system.present?

    messages.each do |msg|
      case msg[:role].to_s
      when "user"
        if msg[:content].is_a?(Array) && msg[:content].any? { |b| b[:type].to_s == "tool_result" }
          # Tool results stored as user messages (Anthropic format) -> convert to OpenAI tool role
          msg[:content].select { |b| b[:type].to_s == "tool_result" }.each do |tr|
            result << { role: "tool", tool_call_id: tr[:tool_use_id], content: tr[:content].to_s }
          end
        else
          result << { role: "user", content: extract_text(msg[:content]) }
        end
      when "assistant"
        entry = { role: "assistant" }
        if msg[:content].is_a?(Array)
          tool_calls = msg[:content].select { |b| b[:type].to_s == "tool_use" }
          text_parts = msg[:content].select { |b| b[:type].to_s == "text" }
          entry[:content] = text_parts.map { |b| b[:text] }.join if text_parts.any?
          if tool_calls.any?
            entry[:tool_calls] = tool_calls.map do |tc|
              {
                id: tc[:id],
                type: "function",
                function: { name: tc[:name], arguments: (tc[:input] || {}).to_json }
              }
            end
          end
        else
          entry[:content] = msg[:content].to_s
        end
        result << entry
      when "tool"
        if msg[:content].is_a?(Array)
          msg[:content].select { |b| b[:type].to_s == "tool_result" }.each do |tr|
            result << { role: "tool", tool_call_id: tr[:tool_use_id], content: tr[:content].to_s }
          end
        end
      end
    end

    result
  end

  def extract_text(content)
    return content.to_s unless content.is_a?(Array)

    content.select { |b| b[:type] == "text" }.map { |b| b[:text] }.join
  end

  def format_tools(tools)
    tools.map do |tool|
      {
        type: "function",
        function: {
          name: tool[:name],
          description: tool[:description],
          parameters: tool[:input_schema]
        }
      }
    end
  end

  def normalize_response(response)
    choice = response.dig("choices", 0)
    message = choice&.dig("message") || {}

    content_blocks = []
    content_blocks << { type: "text", text: message["content"] } if message["content"].present?

    (message["tool_calls"] || []).each do |tc|
      content_blocks << {
        type: "tool_use",
        id: tc["id"],
        name: tc.dig("function", "name"),
        input: JSON.parse(tc.dig("function", "arguments") || "{}")
      }
    end

    stop_reason = case choice&.dig("finish_reason")
    when "stop" then "end_turn"
    when "tool_calls" then "tool_use"
    else choice&.dig("finish_reason") || "end_turn"
    end

    LlmClient::Response.new(
      stop_reason: stop_reason,
      content_blocks: content_blocks,
      usage: {
        input_tokens: response.dig("usage", "prompt_tokens"),
        output_tokens: response.dig("usage", "completion_tokens")
      }
    )
  end
end
