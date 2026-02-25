require "test_helper"

class Webhooks::TelegramControllerTest < ActionDispatch::IntegrationTest
  test "returns not_found for invalid token" do
    post "/webhooks/telegram/invalid_token", params: {
      message: { text: "hello", chat: { id: 12345 } }
    }, as: :json
    assert_response :not_found
  end

  test "accepts valid webhook and enqueues job" do
    channel = channels(:telegram)
    token = channel.config["bot_token"]

    assert_enqueued_with(job: AgentTurnJob) do
      post "/webhooks/telegram/#{token}", params: {
        message: { text: "Hello bot!", chat: { id: 12345 } }
      }, as: :json
    end
    assert_response :ok
  end

  test "ignores messages without text" do
    channel = channels(:telegram)
    token = channel.config["bot_token"]

    assert_no_enqueued_jobs(only: AgentTurnJob) do
      post "/webhooks/telegram/#{token}", params: {
        message: { chat: { id: 12345 } }
      }, as: :json
    end
    assert_response :ok
  end

  test "does not require authentication" do
    channel = channels(:telegram)
    token = channel.config["bot_token"]

    post "/webhooks/telegram/#{token}", params: {
      message: { text: "test", chat: { id: 12345 } }
    }, as: :json
    assert_response :ok
  end
end
