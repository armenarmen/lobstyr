class DashboardController < ApplicationController
  def show
    @agent = current_agent
    @recent_conversations = @agent.conversations.recent.limit(5)
    @memory_count = @agent.memories.count
    @skill_count = Skill.enabled.for_agent(@agent).count
    @messages_today = Message.joins(:conversation)
      .where(conversations: { agent_id: @agent.id })
      .where("messages.created_at >= ?", Time.current.beginning_of_day)
      .count
    @total_conversations = @agent.conversations.count
  end
end
