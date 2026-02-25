class BaseAdapter
  ADAPTERS = {
    "telegram" => "TelegramAdapter",
    "slack" => "SlackAdapter",
    "discord" => "DiscordAdapter",
    "web" => "WebAdapter"
  }.freeze

  def self.for(platform)
    class_name = ADAPTERS[platform.to_s]
    raise "Unknown platform: #{platform}" unless class_name

    class_name.constantize
  end

  def initialize(channel)
    @channel = channel
  end

  def receive(text:, sender_id:)
    conversation = find_or_create_conversation(sender_id)
    AgentTurnJob.perform_later(conversation.id, user_message: text)
    conversation
  end

  def send_message(to:, text:)
    raise NotImplementedError
  end

  private

  def find_or_create_conversation(sender_id)
    @channel.agent.conversations.find_or_create_by!(
      channel_type: @channel.platform,
      channel_identifier: sender_id
    ) do |c|
      c.last_activity_at = Time.current
    end
  end
end
