class Message < ApplicationRecord
  belongs_to :conversation

  validates :role, presence: true, inclusion: { in: %w[user assistant tool] }

  after_create :touch_conversation

  private

  def touch_conversation
    conversation.touch_activity!
  end
end
