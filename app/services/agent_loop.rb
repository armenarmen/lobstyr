class AgentLoop
  MAX_TOOL_ITERATIONS = 25

  class Error < StandardError; end

  def initialize(conversation:, agent: nil, on_event: nil)
    @conversation = conversation
    @agent = agent || conversation.agent
    @on_event = on_event
    @iteration = 0
    Current.agent = @agent
  end

  def run(user_message:)
    persist_user_message(user_message)
    emit(:user_message, { content: user_message })

    loop do
      @iteration += 1
      if @iteration > MAX_TOOL_ITERATIONS
        emit(:error, { message: "Max tool iterations (#{MAX_TOOL_ITERATIONS}) reached" })
        break
      end

      assembler = ContextAssembler.new(agent: @agent, conversation: @conversation)
      response = call_llm(assembler)

      if response.tool_use?
        handle_tool_use(response)
      else
        handle_text_response(response)
        break
      end
    end
  end

  private

  def persist_user_message(content)
    @conversation.messages.create!(role: "user", content: content)
  end

  def call_llm(assembler)
    model_key = select_model
    emit(:llm_call, { model: model_key, iteration: @iteration })

    LlmClient.chat(
      model: model_key,
      system: assembler.system_prompt,
      messages: assembler.messages,
      tools: assembler.tool_schemas.presence,
      stream: build_stream_callback
    )
  rescue LlmClient::Error => e
    emit(:error, { message: e.message })
    raise Error, "LLM error: #{e.message}"
  end

  def select_model
    if defined?(ModelRouter)
      ModelRouter.select_model(
        agent: @agent,
        conversation: @conversation
      )
    else
      @agent.primary_model
    end
  end

  def handle_tool_use(response)
    # Persist assistant message with tool calls
    content_blocks = response.content_blocks
    text_content = response.text
    @conversation.messages.create!(
      role: "assistant",
      content: text_content.presence || "[tool use]",
      metadata: { content_blocks: content_blocks }
    )

    # Execute each tool call
    response.tool_use_blocks.each do |tool_call|
      emit(:tool_call, { name: tool_call[:name], input: tool_call[:input], id: tool_call[:id] })

      result = execute_tool(tool_call)

      emit(:tool_result, { name: tool_call[:name], result: result.truncate(1000), id: tool_call[:id] })

      # Persist tool result
      @conversation.messages.create!(
        role: "user",
        content: nil,
        metadata: {
          content_blocks: [ {
            type: "tool_result",
            tool_use_id: tool_call[:id],
            content: result
          } ]
        }
      )
    end
  end

  def execute_tool(tool_call)
    # Check permissions
    if defined?(PermissionChecker)
      decision = PermissionChecker.check(
        agent: @agent,
        tool_name: tool_call[:name],
        input: tool_call[:input]
      )

      case decision
      when :deny
        emit(:tool_denied, { name: tool_call[:name] })
        return "Permission denied: #{tool_call[:name]}"
      when :ask
        emit(:approval_request, { name: tool_call[:name], input: tool_call[:input], id: tool_call[:id] })
        return "Approval required: #{tool_call[:name]} (waiting for user)"
      end
    end

    ToolExecutor.execute(tool_call[:name], tool_call[:input])
  rescue => e
    "Error executing #{tool_call[:name]}: #{e.message}"
  end

  def handle_text_response(response)
    content = response.text
    @conversation.messages.create!(
      role: "assistant",
      content: content,
      metadata: { content_blocks: response.content_blocks }
    )
    emit(:assistant_message, { content: content })
  end

  def build_stream_callback
    return nil unless @on_event

    proc do |event|
      emit(event[:type], event)
    end
  end

  def emit(type, data = {})
    @on_event&.call({ type: type, **data })
  end
end
