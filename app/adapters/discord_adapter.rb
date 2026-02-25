class DiscordAdapter < BaseAdapter
  DISCORD_API = "https://discord.com/api/v10".freeze

  def send_message(to:, text:)
    token = @channel.config&.dig("bot_token")
    raise "Discord bot token not configured" unless token.present?

    channel_id = to || @channel.config&.dig("default_channel_id")
    raise "No Discord channel specified" unless channel_id.present?

    conn = Faraday.new(url: DISCORD_API) do |f|
      f.options.timeout = 10
    end

    conn.post("/channels/#{channel_id}/messages") do |req|
      req.headers["Content-Type"] = "application/json"
      req.headers["Authorization"] = "Bot #{token}"
      req.body = { content: text }.to_json
    end
  end
end
