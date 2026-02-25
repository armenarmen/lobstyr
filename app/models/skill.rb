class Skill < ApplicationRecord
  belongs_to :agent, optional: true

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true

  scope :enabled, -> { where(enabled: true) }
  scope :for_agent, ->(agent) { where(agent_id: [ agent.id, nil ]) }

  before_validation :generate_slug, if: -> { slug.blank? && name.present? }

  def triggers
    metadata&.dig("triggers") || []
  end

  def always_on?
    triggers.empty? || triggers.include?("always")
  end

  private

  def generate_slug
    self.slug = name.parameterize
  end
end
