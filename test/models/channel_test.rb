require "test_helper"

class ChannelTest < ActiveSupport::TestCase
  test "validates platform presence" do
    channel = Channel.new(agent: agents(:default))
    assert_not channel.valid?
    assert_includes channel.errors[:platform], "can't be blank"
  end

  test "active scope returns active channels" do
    active = Channel.active
    active.each { |c| assert_equal "active", c.status }
    assert_not active.include?(channels(:paused_discord))
  end

  test "with_config_value scope queries JSON" do
    telegram = Channel.with_config_value("bot_token", "123456789:ABCdefGHIjklMNOpqrsTUVwxyz")
    assert telegram.any?, "Should find telegram channel by bot_token"
    assert_equal "telegram", telegram.first.platform
  end

  test "config is a hash" do
    channel = channels(:telegram)
    assert channel.config.is_a?(Hash), "Config should be a Hash, got #{channel.config.class}"
    assert_equal "123456789:ABCdefGHIjklMNOpqrsTUVwxyz", channel.config["bot_token"]
  end
end
