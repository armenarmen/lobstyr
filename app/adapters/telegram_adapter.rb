class TelegramAdapter < BaseAdapter
  def send_message(to:, text:)
    token = @channel.config&.dig("bot_token")
    raise "Telegram bot token not configured" unless token.present?

    conn = Faraday.new(url: "https://api.telegram.org") do |f|
      f.options.timeout = 10
    end

    conn.post("/bot#{token}/sendMessage") do |req|
      req.headers["Content-Type"] = "application/json"
      req.body = { chat_id: to, text: text, parse_mode: "Markdown" }.to_json
    end
  end
end
