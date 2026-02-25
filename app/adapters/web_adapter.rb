class WebAdapter < BaseAdapter
  def send_message(to:, text:)
    conversation = Conversation.find_by(id: to)
    return unless conversation

    AgentChannel.broadcast_to(conversation, {
      type: :assistant_message,
      content: text
    })
  end
end
