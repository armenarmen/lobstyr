require "test_helper"

class ConversationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    # Authenticate
    post login_path, params: { password: "test" }
  end

  test "index shows conversations" do
    get conversations_path
    assert_response :success
  end

  test "show displays conversation" do
    get conversation_path(conversations(:web_chat))
    assert_response :success
  end

  test "create makes new conversation" do
    assert_difference "Conversation.count", 1 do
      post conversations_path
    end
    assert_redirected_to conversation_path(Conversation.last)
  end

  test "update renames conversation" do
    conv = conversations(:web_chat)
    patch conversation_path(conv), params: { conversation: { title: "Renamed" } }
    assert_redirected_to conversation_path(conv)
    assert_equal "Renamed", conv.reload.title
  end

  test "destroy deletes conversation" do
    conv = conversations(:web_chat)
    assert_difference "Conversation.count", -1 do
      delete conversation_path(conv)
    end
    assert_redirected_to conversations_path
  end

  test "requires authentication" do
    delete logout_path
    get conversations_path
    assert_redirected_to login_path
  end
end
