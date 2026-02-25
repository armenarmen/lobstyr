module Webhooks
  class SlackController < ApplicationController
    skip_before_action :authenticate!
    skip_before_action :verify_authenticity_token

    def create
      # Handle Slack URL verification challenge
      if params[:type] == "url_verification"
        render json: { challenge: params[:challenge] }
        return
      end

      # Handle event callbacks
      if params[:type] == "event_callback"
        handle_event
      end

      head :ok
    end

    private

    def handle_event
      event = params[:event]
      return unless event

      # Only handle messages (not bot messages, not edits)
      return unless event[:type] == "message"
      return if event[:subtype].present? # skip bot messages, edits, etc.
      return if event[:bot_id].present?

      text = event[:text]
      channel_id = event[:channel]
      user_id = event[:user]

      return unless text.present? && user_id.present?

      # Find the Slack channel by team_id or just the first active one
      team_id = params[:team_id]
      channel = find_channel(team_id)
      return unless channel

      # Verify request signature
      return unless verify_slack_signature(channel)

      adapter = SlackAdapter.new(channel)
      adapter.receive(text: text, sender_id: "#{channel_id}:#{user_id}")
    end

    def find_channel(team_id)
      channels = Channel.active.where(platform: "slack")
      if team_id.present?
        channels.with_config_value("team_id", team_id).first || channels.first
      else
        channels.first
      end
    end

    def verify_slack_signature(channel)
      signing_secret = channel.config&.dig("signing_secret")
      return true unless signing_secret.present? # Skip if not configured

      timestamp = request.headers["X-Slack-Request-Timestamp"]
      signature = request.headers["X-Slack-Signature"]

      return false unless timestamp.present? && signature.present?

      # Reject requests older than 5 minutes
      return false if (Time.now.to_i - timestamp.to_i).abs > 300

      body = request.body.read
      request.body.rewind

      sig_basestring = "v0:#{timestamp}:#{body}"
      computed = "v0=#{OpenSSL::HMAC.hexdigest("SHA256", signing_secret, sig_basestring)}"

      ActiveSupport::SecurityUtils.secure_compare(computed, signature)
    end
  end
end
