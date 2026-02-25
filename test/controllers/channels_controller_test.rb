require "test_helper"

class ChannelsControllerTest < ActionDispatch::IntegrationTest
  setup do
    post login_path, params: { password: "test" }
  end

  test "index shows channels" do
    get channels_path
    assert_response :success
  end

  test "new shows form" do
    get new_channel_path(platform: "telegram")
    assert_response :success
  end

  test "create adds channel" do
    assert_difference "Channel.count", 1 do
      post channels_path, params: {
        channel: {
          platform: "telegram",
          status: "active",
          config: { bot_token: "test_token_123" }
        }
      }
    end
    assert_redirected_to channels_path
  end

  test "edit shows form" do
    get edit_channel_path(channels(:telegram))
    assert_response :success
  end

  test "update modifies channel" do
    channel = channels(:telegram)
    patch channel_path(channel), params: {
      channel: { status: "paused", config: { bot_token: "new_token" } }
    }
    assert_redirected_to channels_path
    assert_equal "paused", channel.reload.status
  end

  test "destroy removes channel" do
    assert_difference "Channel.count", -1 do
      delete channel_path(channels(:telegram))
    end
    assert_redirected_to channels_path
  end
end
