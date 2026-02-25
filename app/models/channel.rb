class Channel < ApplicationRecord
  belongs_to :agent

  validates :platform, presence: true

  scope :active, -> { where(status: "active") }

  # SQLite-compatible JSON query using json_extract
  scope :with_config_value, ->(key, value) {
    where("json_extract(config, ?) = ?", "$.#{key}", value)
  }
end
