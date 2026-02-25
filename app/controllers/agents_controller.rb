class AgentsController < ApplicationController
  def edit
    @agent = current_agent
  end

  def update
    @agent = current_agent
    if @agent.update(agent_params)
      redirect_to edit_agent_path(@agent), notice: "Settings updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def agent_params
    params.require(:agent).permit(
      :name, :soul, :heartbeat_instructions, :heartbeat_interval_minutes,
      :heartbeat_enabled, :primary_model, :heartbeat_model, :autonomy_level
    )
  end
end
