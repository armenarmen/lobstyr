module Webhooks
  class DiscordController < ApplicationController
    skip_before_action :authenticate!
    skip_before_action :verify_authenticity_token

    def create
      body = request.body.read
      request.body.rewind

      # Discord sends interactions — verify signature first
      channel = Channel.active.where(platform: "discord").first
      return head(:not_found) unless channel

      unless verify_discord_signature(channel, body)
        return head(:unauthorized)
      end

      payload = JSON.parse(body)

      case payload["type"]
      when 1
        # PING — Discord verification
        render json: { type: 1 }
      when 2
        # APPLICATION_COMMAND — slash commands
        handle_slash_command(channel, payload)
      else
        head :ok
      end
    end

    private

    def handle_slash_command(channel, payload)
      text = extract_text(payload)
      user_id = payload.dig("member", "user", "id") || payload.dig("user", "id")
      channel_id = payload["channel_id"]

      return head(:ok) unless text.present? && user_id.present?

      adapter = DiscordAdapter.new(channel)
      adapter.receive(text: text, sender_id: "#{channel_id}:#{user_id}")

      # Acknowledge the interaction (deferred response)
      render json: {
        type: 5 # DEFERRED_CHANNEL_MESSAGE_WITH_SOURCE
      }
    end

    def extract_text(payload)
      # For slash commands, extract the text option
      options = payload.dig("data", "options") || []
      text_option = options.find { |o| o["name"] == "message" || o["name"] == "text" }
      text_option&.dig("value") || payload.dig("data", "name")
    end

    def verify_discord_signature(channel, body)
      public_key = channel.config&.dig("public_key")
      return true unless public_key.present? # Skip if not configured

      signature = request.headers["X-Signature-Ed25519"]
      timestamp = request.headers["X-Signature-Timestamp"]

      return false unless signature.present? && timestamp.present?

      begin
        verify_key = OpenSSL::PKey.read([ public_key ].pack("H*"))
        message = "#{timestamp}#{body}"
        verify_key.verify(nil, [ signature ].pack("H*"), message)
      rescue => e
        Rails.logger.warn("[Discord] Signature verification failed: #{e.message}")
        false
      end
    end
  end
end
