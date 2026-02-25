module Webhooks
  class TelegramController < ApplicationController
    skip_before_action :authenticate!
    skip_before_action :verify_authenticity_token

    def create
      token = params[:token]
      channel = Channel.active.with_config_value("bot_token", token).first

      unless channel
        head :not_found
        return
      end

      message = params.dig(:message)
      text = message&.dig(:text)
      chat_id = message&.dig(:chat, :id)&.to_s

      unless text.present? && chat_id.present?
        head :ok
        return
      end

      adapter = TelegramAdapter.new(channel)
      adapter.receive(text: text, sender_id: chat_id)

      head :ok
    end
  end
end
