class ToolApprovalsController < ApplicationController
  def index
    @approvals = current_agent.tool_approvals.order(:tool_name)
  end

  def create
    @approval = current_agent.tool_approvals.new(approval_params)
    if @approval.save
      redirect_to tool_approvals_path, notice: "Approval rule created"
    else
      @approvals = current_agent.tool_approvals.order(:tool_name)
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    current_agent.tool_approvals.find(params[:id]).destroy
    redirect_to tool_approvals_path, notice: "Approval rule deleted"
  end

  # POST /tool_approvals/respond — called from in-chat approve/deny buttons
  def respond_to_request
    conversation = current_agent.conversations.find(params[:conversation_id])
    tool_name = params[:tool_name]
    decision = params[:decision] # "allow" or "deny"

    unless decision.in?(%w[allow deny])
      head :unprocessable_entity
      return
    end

    # Create a persistent approval rule for this tool
    pattern = params[:pattern].presence
    current_agent.tool_approvals.find_or_create_by!(
      tool_name: tool_name,
      pattern: pattern || ""
    ) do |a|
      a.decision = decision
      a.reason = "Approved in chat"
    end.update!(decision: decision)

    if decision == "allow"
      # Re-trigger the agent turn with the last user message
      last_user_msg = conversation.messages.where(role: "user")
                                  .where("metadata IS NULL OR json_extract(metadata, '$.content_blocks') IS NULL")
                                  .order(:created_at).last

      if last_user_msg
        # Delete the failed tool result and assistant messages after the last real user message
        conversation.messages.where("created_at > ?", last_user_msg.created_at).destroy_all
        last_user_msg.destroy

        AgentTurnJob.perform_later(conversation.id, user_message: last_user_msg.content)
      end
    end

    # Broadcast approval decision to the chat
    AgentChannel.broadcast_to(conversation, {
      type: :approval_response,
      tool_name: tool_name,
      decision: decision
    })

    head :ok
  end

  private

  def approval_params
    params.require(:tool_approval).permit(:tool_name, :pattern, :decision, :reason)
  end
end
