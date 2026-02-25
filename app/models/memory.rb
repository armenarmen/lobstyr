class Memory < ApplicationRecord
  belongs_to :agent

  validates :content, presence: true

  scope :recent, -> { order(last_accessed_at: :desc) }
  scope :by_category, ->(cat) { where(category: cat) }
  scope :search, ->(query) { where("content LIKE ? OR key LIKE ?", "%#{query}%", "%#{query}%") }
end
