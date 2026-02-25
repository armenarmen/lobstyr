class LlmClient::Anthropic
  MAX_TOKENS = 8192

  def chat(model_id:, system: nil, messages:, tools: nil, config: {}, stream: nil)
    client = build_client

    params = {
      model: model_id,
      max_tokens: config[:max_tokens] || MAX_TOKENS,
      messages: format_messages(messages)
    }
    params[:system] = system if system.present?
    params[:tools] = format_tools(tools) if tools.present?

    if stream
      stream_response(client, params, stream)
    else
      response = client.messages.create(**params)
      normalize_response(response)
    end
  end

  private

  def build_client
    api_key = provider_config[:api_key]
    raise LlmClient::ConfigurationError, "Anthropic API key not configured" if api_key.blank?

    ::Anthropic::Client.new(api_key: api_key)
  end

  def provider_config
    Rails.application.config.lobstyr.dig(:providers, :anthropic) || {}
  end

  def format_messages(messages)
    messages.map do |msg|
      formatted = { role: msg[:role].to_s }
      if msg[:content].is_a?(Array)
        formatted[:content] = msg[:content].map { |block| format_content_block(block) }
      else
        formatted[:content] = msg[:content].to_s
      end
      formatted
    end
  end

  def format_content_block(block)
    case block[:type].to_s
    when "tool_use"
      { type: "tool_use", id: block[:id], name: block[:name], input: block[:input] }
    when "tool_result"
      { type: "tool_result", tool_use_id: block[:tool_use_id], content: block[:content].to_s }
    else
      { type: "text", text: block[:text].to_s }
    end
  end

  def format_tools(tools)
    tools.map do |tool|
      {
        name: tool[:name],
        description: tool[:description],
        input_schema: tool[:input_schema]
      }
    end
  end

  def normalize_response(response)
    content_blocks = response.content.map do |block|
      case block.type
      when "text"
        { type: "text", text: block.text }
      when "tool_use"
        { type: "tool_use", id: block.id, name: block.name, input: block.input }
      else
        { type: block.type }
      end
    end

    LlmClient::Response.new(
      stop_reason: response.stop_reason,
      content_blocks: content_blocks,
      usage: {
        input_tokens: response.usage&.input_tokens,
        output_tokens: response.usage&.output_tokens
      }
    )
  end

  def stream_response(client, params, callback)
    accumulated_blocks = []
    current_block = nil

    params[:stream] = true
    client.messages.create(**params) do |event|
      case event.type
      when "content_block_start"
        current_block = event.content_block
        if current_block.type == "tool_use"
          callback.call({ type: :tool_call_start, name: current_block.name, id: current_block.id })
        end
      when "content_block_delta"
        delta = event.delta
        if delta.type == "text_delta"
          callback.call({ type: :text_delta, text: delta.text })
        elsif delta.type == "input_json_delta"
          callback.call({ type: :tool_input_delta, partial_json: delta.partial_json })
        end
      when "content_block_stop"
        if current_block
          block = normalize_content_block(current_block)
          accumulated_blocks << block if block
        end
      when "message_stop"
        # Final response
      end
    end

    # Return a synthetic response from accumulated data
    LlmClient::Response.new(
      stop_reason: "end_turn",
      content_blocks: accumulated_blocks,
      usage: {}
    )
  rescue => e
    raise LlmClient::ProviderError, "Anthropic streaming error: #{e.message}"
  end

  def normalize_content_block(block)
    case block.type
    when "text"
      { type: "text", text: block.text }
    when "tool_use"
      { type: "tool_use", id: block.id, name: block.name, input: block.input }
    else
      nil
    end
  end
end
