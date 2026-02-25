class Agent < ApplicationRecord
  enum :autonomy_level, { full: 0, supervised: 1, locked: 2 }

  has_many :conversations, dependent: :destroy
  has_many :memories, dependent: :destroy
  has_many :skills, dependent: :destroy
  has_many :channels, dependent: :destroy
  has_many :tool_approvals, dependent: :destroy

  validates :name, presence: true

  def self.default
    first || create!(
      name: "Lobstyr",
      soul: File.read(Rails.root.join("lobstyr/SOUL.md")),
      heartbeat_instructions: File.read(Rails.root.join("lobstyr/HEARTBEAT.md")),
      primary_model: config.dig(:defaults, :primary_model) || "claude_sonnet",
      heartbeat_model: config.dig(:defaults, :heartbeat_model) || "claude_haiku"
    )
  end

  def self.config
    Rails.application.config.lobstyr
  end
end
