class SlackAdapter < BaseAdapter
  def send_message(to:, text:)
    token = @channel.config&.dig("bot_token")
    raise "Slack bot token not configured" unless token.present?

    channel_id = to || @channel.config&.dig("default_channel_id")
    raise "No Slack channel specified" unless channel_id.present?

    conn = Faraday.new(url: "https://slack.com") do |f|
      f.options.timeout = 10
    end

    conn.post("/api/chat.postMessage") do |req|
      req.headers["Content-Type"] = "application/json"
      req.headers["Authorization"] = "Bearer #{token}"
      req.body = { channel: channel_id, text: text }.to_json
    end
  end
end
