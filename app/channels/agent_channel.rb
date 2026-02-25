class AgentChannel < ApplicationCable::Channel
  def subscribed
    @conversation = Conversation.find(params[:conversation_id])
    stream_for @conversation
  end

  def receive(data)
    return unless data["message"].present?

    AgentTurnJob.perform_later(
      @conversation.id,
      user_message: data["message"]
    )
  end
end
