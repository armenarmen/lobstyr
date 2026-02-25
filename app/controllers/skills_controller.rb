class SkillsController < ApplicationController
  def index
    @skills = Skill.for_agent(current_agent).order(:name)
  end

  def new
    @skill = Skill.new(agent: current_agent)
  end

  def create
    @skill = Skill.new(skill_params)
    @skill.agent = current_agent
    @skill.source = "database"

    if @skill.save
      redirect_to skills_path, notice: "Skill created"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @skill = Skill.find(params[:id])
  end

  def update
    @skill = Skill.find(params[:id])
    if @skill.update(skill_params)
      redirect_to skills_path, notice: "Skill updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    Skill.find(params[:id]).destroy
    redirect_to skills_path, notice: "Skill deleted"
  end

  private

  def skill_params
    params.require(:skill).permit(:name, :slug, :instructions, :enabled)
  end
end
