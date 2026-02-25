class MemoriesController < ApplicationController
  def index
    @memories = current_agent.memories.recent
    @memories = @memories.search(params[:q]) if params[:q].present?
    @memories = @memories.limit(100)
  end

  def edit
    @memory = current_agent.memories.find(params[:id])
  end

  def update
    @memory = current_agent.memories.find(params[:id])
    if @memory.update(memory_params)
      redirect_to memories_path, notice: "Memory updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    current_agent.memories.find(params[:id]).destroy
    redirect_to memories_path, notice: "Memory deleted"
  end

  private

  def memory_params
    params.require(:memory).permit(:content, :category, :key)
  end
end
