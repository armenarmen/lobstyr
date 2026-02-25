module ChannelsHelper
  def platform_icon(platform)
    case platform
    when "telegram" then "TG"
    when "slack" then "SK"
    when "discord" then "DC"
    when "web" then "WB"
    else "CH"
    end
  end

  def mask_config_value(key, value)
    return value unless key.to_s.match?(/token|secret|key/i)
    return value if value.to_s.length < 8

    "#{value[0..3]}...#{value[-4..]}"
  end

  def webhooks_telegram_display_url(token)
    "#{request.base_url}/webhooks/telegram/#{token}"
  end
end
