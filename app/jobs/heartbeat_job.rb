class HeartbeatJob < ApplicationJob
  queue_as :default

  MAX_HEARTBEAT_MESSAGES = 100

  def perform
    Agent.where(heartbeat_enabled: true).find_each do |agent|
      process_heartbeat(agent)
    rescue => e
      Rails.logger.error("[HeartbeatJob] Error for agent #{agent.id}: #{e.message}")
    end
  end

  private

  def process_heartbeat(agent)
    conversation = find_or_create_heartbeat_conversation(agent)

    # Truncate to prevent unbounded growth
    truncate_conversation!(conversation)

    on_event = proc do |event|
      case event[:type]
      when :assistant_message
        # Suppress HEARTBEAT_OK responses
        if event[:content]&.strip == "HEARTBEAT_OK"
          Rails.logger.info("[HeartbeatJob] Agent #{agent.name}: all clear")
        else
          Rails.logger.info("[HeartbeatJob] Agent #{agent.name}: #{event[:content]&.truncate(200)}")
        end
      end
    end

    AgentLoop.new(
      conversation: conversation,
      agent: agent,
      on_event: on_event
    ).run(user_message: agent.heartbeat_instructions || default_heartbeat)
  end

  def find_or_create_heartbeat_conversation(agent)
    agent.conversations.find_or_create_by!(channel_type: "heartbeat") do |c|
      c.title = "Heartbeat"
      c.last_activity_at = Time.current
    end
  end

  def truncate_conversation!(conversation)
    count = conversation.messages.count
    if count > MAX_HEARTBEAT_MESSAGES
      excess = count - MAX_HEARTBEAT_MESSAGES
      conversation.messages.order(:created_at).limit(excess).delete_all
    end
  end

  def default_heartbeat
    File.read(Rails.root.join("lobstyr/HEARTBEAT.md"))
  rescue
    "Perform your heartbeat check."
  end
end
