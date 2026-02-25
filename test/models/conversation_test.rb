require "test_helper"

class ConversationTest < ActiveSupport::TestCase
  test "generates session_key on create" do
    conv = Conversation.create!(
      agent: agents(:default),
      channel_type: "web",
      last_activity_at: Time.current
    )
    assert conv.session_key.present?
  end

  test "does not overwrite existing session_key" do
    conv = Conversation.create!(
      agent: agents(:default),
      session_key: "custom_key_123",
      channel_type: "web",
      last_activity_at: Time.current
    )
    assert_equal "custom_key_123", conv.session_key
  end

  test "display_title returns title when present" do
    conv = conversations(:web_chat)
    assert_equal "Test Conversation", conv.display_title
  end

  test "display_title falls back to id-based name" do
    conv = Conversation.new(id: 42)
    assert_equal "Conversation #42", conv.display_title
  end

  test "touch_activity! updates last_activity_at" do
    conv = conversations(:web_chat)
    old_time = conv.last_activity_at
    conv.touch_activity!
    assert conv.last_activity_at > old_time
  end

  test "messages_for_llm returns properly formatted messages" do
    conv = conversations(:web_chat)
    messages = conv.messages_for_llm
    assert messages.is_a?(Array)
    messages.each do |msg|
      assert msg.key?(:role)
      assert msg.key?(:content)
    end
  end

  test "recent scope orders by last_activity_at desc" do
    convs = Conversation.recent.to_a
    convs.each_cons(2) do |a, b|
      assert a.last_activity_at >= b.last_activity_at if a.last_activity_at && b.last_activity_at
    end
  end
end
