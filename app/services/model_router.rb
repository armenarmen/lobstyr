class ModelRouter
  # Heuristic thresholds
  LONG_INPUT_THRESHOLD = 2000
  LONG_CONVERSATION_THRESHOLD = 20
  CODE_BLOCK_PATTERN = /```[\s\S]*?```/

  def self.select_model(agent:, conversation:)
    new(agent: agent, conversation: conversation).select
  end

  def initialize(agent:, conversation:)
    @agent = agent
    @conversation = conversation
  end

  def select
    complexity = assess_complexity
    if complexity >= 3
      @agent.primary_model
    else
      cheap_model || @agent.primary_model
    end
  end

  private

  def assess_complexity
    score = 0
    recent_messages = @conversation.messages.order(created_at: :desc).limit(5)
    last_user_msg = recent_messages.find { |m| m.role == "user" }

    return 3 unless last_user_msg # Default to primary if no messages

    content = last_user_msg.content || ""

    # Long input
    score += 1 if content.length > LONG_INPUT_THRESHOLD

    # Contains code blocks
    score += 1 if content.match?(CODE_BLOCK_PATTERN)

    # Long conversation
    score += 1 if @conversation.messages.count > LONG_CONVERSATION_THRESHOLD

    # Contains technical keywords
    score += 1 if content.match?(/\b(implement|refactor|debug|analyze|architecture|design)\b/i)

    score
  end

  def cheap_model
    # Find a cheap model from the same provider as the agent's primary model
    models = Rails.application.config.lobstyr[:models] || {}
    primary = models[@agent.primary_model&.to_sym]
    return nil unless primary

    provider = primary[:provider]
    cheap = models.find do |key, config|
      config[:provider] == provider &&
        key.to_s != @agent.primary_model &&
        (key.to_s.include?("haiku") || key.to_s.include?("mini"))
    end
    cheap&.first&.to_s
  end
end
