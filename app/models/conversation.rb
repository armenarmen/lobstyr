class Conversation < ApplicationRecord
  belongs_to :agent
  has_many :messages, dependent: :destroy

  scope :recent, -> { order(last_activity_at: :desc) }

  before_create :generate_session_key

  def touch_activity!
    update!(last_activity_at: Time.current)
  end

  def messages_for_llm
    messages.order(:created_at).map do |msg|
      if msg.metadata.present? && msg.metadata["content_blocks"].present?
        { role: msg.role.to_sym, content: msg.metadata["content_blocks"].map(&:deep_symbolize_keys) }
      else
        { role: msg.role.to_sym, content: msg.content }
      end
    end
  end

  def display_title
    title.presence || "Conversation ##{id}"
  end

  private

  def generate_session_key
    self.session_key ||= SecureRandom.hex(16)
  end
end
