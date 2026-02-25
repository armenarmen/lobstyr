class ChannelDeliveryJob < ApplicationJob
  queue_as :default

  def perform(channel_id, text:, to: nil)
    channel = Channel.find(channel_id)
    adapter = BaseAdapter.for(channel.platform)
    adapter.new(channel).send_message(to: to, text: text)
  rescue => e
    Rails.logger.error("[ChannelDeliveryJob] Error delivering to channel #{channel_id}: #{e.message}")
  end
end
