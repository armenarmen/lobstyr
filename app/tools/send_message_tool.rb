class SendMessageTool < BaseTool
  def self.description
    "Send a message through a channel (e.g., Telegram, Slack, Discord, web). Use this to proactively reach out to the user through a specific platform."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        platform: {
          type: "string",
          enum: %w[telegram slack discord web],
          description: "The platform to send through (telegram, slack, discord, web)"
        },
        to: {
          type: "string",
          description: "The recipient identifier (chat_id for telegram, conversation_id for web)"
        },
        text: {
          type: "string",
          description: "The message text to send"
        }
      },
      required: [ "platform", "to", "text" ]
    }
  end

  def self.default_permission
    :ask
  end

  def execute(input)
    agent = Current.agent
    return "Error: no active agent" unless agent

    platform = input["platform"] || input[:platform]
    to = input["to"] || input[:to]
    text = input["text"] || input[:text]

    channel = agent.channels.active.find_by(platform: platform)
    return "No active #{platform} channel configured" unless channel

    ChannelDeliveryJob.perform_later(channel.id, text: text, to: to)
    "Message queued for delivery via #{platform}"
  rescue => e
    "Error sending message: #{e.message}"
  end
end
