# Create default agent
Agent.find_or_create_by!(name: "Lobstyr") do |agent|
  agent.soul = File.read(Rails.root.join("lobstyr/SOUL.md"))
  agent.heartbeat_instructions = File.read(Rails.root.join("lobstyr/HEARTBEAT.md"))
  agent.primary_model = "claude_sonnet"
  agent.heartbeat_model = "claude_haiku"
  agent.heartbeat_enabled = false
  agent.autonomy_level = :full
end

puts "Seeded default agent: Lobstyr"
