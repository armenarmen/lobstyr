class ConversationsController < ApplicationController
  def index
    @conversations = current_agent.conversations.recent.limit(50)
  end

  def show
    @conversation = current_agent.conversations.find(params[:id])
    @messages = @conversation.messages.order(:created_at)
  end

  def create
    @conversation = current_agent.conversations.create!(
      title: params[:title].presence,
      channel_type: "web",
      last_activity_at: Time.current
    )
    redirect_to @conversation
  end
end
