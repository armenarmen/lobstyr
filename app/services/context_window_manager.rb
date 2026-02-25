class ContextWindowManager
  MAX_TOKENS = 150_000
  RECENT_MESSAGES_KEEP = 20
  APPROX_CHARS_PER_TOKEN = 4

  def self.manage(conversation:, messages:)
    new(conversation: conversation, messages: messages).manage
  end

  def initialize(conversation:, messages:)
    @conversation = conversation
    @messages = messages
  end

  def manage
    estimated_tokens = estimate_tokens(@messages)
    return @messages if estimated_tokens < MAX_TOKENS

    # Keep recent messages verbatim
    recent = @messages.last(RECENT_MESSAGES_KEEP)
    older = @messages[0...-RECENT_MESSAGES_KEEP]

    return recent if older.empty?

    # Use cached summary or generate new one
    summary = @conversation.summary
    if summary.blank?
      summary = summarize_messages(older)
      @conversation.update_column(:summary, summary)
    end

    # Prepend summary as a system-like user message
    summary_message = { role: :user, content: "[Previous conversation summary: #{summary}]" }
    [ summary_message ] + recent
  end

  private

  def estimate_tokens(messages)
    total_chars = messages.sum do |msg|
      content = msg[:content]
      if content.is_a?(Array)
        content.sum { |b| (b[:text] || b[:content] || "").length }
      else
        content.to_s.length
      end
    end
    total_chars / APPROX_CHARS_PER_TOKEN
  end

  def summarize_messages(messages)
    text = messages.map do |msg|
      "#{msg[:role]}: #{extract_text(msg[:content])}"
    end.join("\n")

    # Use cheap model for summarization
    config = Rails.application.config.lobstyr
    cheap_model = config.dig(:defaults, :heartbeat_model) || config.dig(:defaults, :primary_model)

    begin
      response = LlmClient.chat(
        model: cheap_model,
        system: "Summarize this conversation concisely, preserving key facts and decisions. Max 500 words.",
        messages: [ { role: :user, content: text.truncate(20_000) } ]
      )
      response.text
    rescue => e
      Rails.logger.error("[ContextWindowManager] Summarization failed: #{e.message}")
      "Earlier conversation covered: #{text.truncate(2000)}"
    end
  end

  def extract_text(content)
    if content.is_a?(Array)
      content.filter_map { |b| b[:text] || b[:content] }.join(" ")
    else
      content.to_s
    end
  end
end
