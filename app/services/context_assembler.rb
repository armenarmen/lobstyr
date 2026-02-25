class ContextAssembler
  TOKEN_BUDGET_MEMORIES = 4000
  APPROX_CHARS_PER_TOKEN = 4

  def initialize(agent:, conversation:)
    @agent = agent
    @conversation = conversation
  end

  def system_prompt
    parts = []

    # Soul
    parts << @agent.soul if @agent.soul.present?

    # Date/time context
    parts << "Current date and time: #{Time.current.strftime('%Y-%m-%d %H:%M:%S %Z')}"

    # Memories (with token budget)
    memories = load_memories
    if memories.any?
      parts << "## Your Memories\n\n#{memories.join("\n\n")}"
    end

    # Skills
    skills = load_skills
    if skills.any?
      parts << "## Active Skills\n\n#{skills.join("\n\n")}"
    end

    # Tool instructions
    parts << tool_instructions

    parts.compact_blank.join("\n\n---\n\n")
  end

  def messages
    raw_messages = @conversation.messages_for_llm
    ContextWindowManager.manage(conversation: @conversation, messages: raw_messages)
  end

  def tool_schemas
    ToolRegistry.enabled_schemas_for(@agent)
  end

  private

  def load_memories
    return [] unless defined?(Memory)

    budget_chars = TOKEN_BUDGET_MEMORIES * APPROX_CHARS_PER_TOKEN
    total_chars = 0

    @agent.memories
      .order(last_accessed_at: :desc)
      .limit(50)
      .filter_map do |memory|
        entry = "- **#{memory.category}**#{memory.key ? " (#{memory.key})" : ""}: #{memory.content}"
        total_chars += entry.length
        break if total_chars > budget_chars
        memory.update_column(:last_accessed_at, Time.current)
        entry
      end
  end

  def load_skills
    return [] unless defined?(SkillLoader)

    SkillLoader.new(@agent).load.map do |skill|
      "### #{skill[:name]}\n#{skill[:instructions]}"
    end
  end

  def tool_instructions
    <<~INSTRUCTIONS
      ## Tool Usage

      You have access to tools. When you need to use a tool, respond with a tool_use block.
      After receiving tool results, continue your reasoning or respond to the user.
      Use tools when they would help accomplish the user's request.
      Be judicious - don't use tools unnecessarily.
    INSTRUCTIONS
  end
end
