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

  private

  def approval_params
    params.require(:tool_approval).permit(:tool_name, :pattern, :decision, :reason)
  end
end
