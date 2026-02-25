class ConversationsController < ApplicationController
  before_action :set_conversation, only: [ :show, :update, :destroy ]

  def index
    @conversations = current_agent.conversations.recent.limit(50)
  end

  def show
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

  def update
    if @conversation.update(conversation_params)
      redirect_to @conversation, notice: "Conversation updated"
    else
      @messages = @conversation.messages.order(:created_at)
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    @conversation.destroy
    redirect_to conversations_path, notice: "Conversation deleted"
  end

  private

  def set_conversation
    @conversation = current_agent.conversations.find(params[:id])
  end

  def conversation_params
    params.require(:conversation).permit(:title)
  end
end
