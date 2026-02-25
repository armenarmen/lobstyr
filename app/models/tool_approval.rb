class ToolApproval < ApplicationRecord
  belongs_to :agent

  validates :tool_name, presence: true
  validates :decision, presence: true, inclusion: { in: %w[allow deny ask] }
end
