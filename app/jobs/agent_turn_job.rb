class AgentTurnJob < ApplicationJob
  queue_as :agent
  limits_concurrency to: 1, key: ->(conversation_id, **) { "agent_turn:#{conversation_id}" }

  def perform(conversation_id, user_message:)
    conversation = Conversation.find(conversation_id)
    agent = conversation.agent

    on_event = proc do |event|
      AgentChannel.broadcast_to(conversation, event)
    end

    AgentLoop.new(
      conversation: conversation,
      agent: agent,
      on_event: on_event
    ).run(user_message: user_message)
  rescue => e
    AgentChannel.broadcast_to(
      Conversation.find_by(id: conversation_id),
      { type: :error, message: e.message }
    )
    raise
  end
end
