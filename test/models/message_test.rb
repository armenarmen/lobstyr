require "test_helper"

class MessageTest < ActiveSupport::TestCase
  test "validates role presence" do
    msg = Message.new(conversation: conversations(:web_chat), role: nil)
    assert_not msg.valid?
    assert_includes msg.errors[:role], "can't be blank"
  end

  test "validates role inclusion" do
    msg = Message.new(conversation: conversations(:web_chat), role: "invalid")
    assert_not msg.valid?
    assert_includes msg.errors[:role], "is not included in the list"
  end

  test "valid roles" do
    %w[user assistant tool].each do |role|
      msg = Message.new(conversation: conversations(:web_chat), role: role, content: "test")
      assert msg.valid?, "Expected role '#{role}' to be valid"
    end
  end

  test "touches conversation on create" do
    conv = conversations(:web_chat)
    old_time = conv.last_activity_at

    Message.create!(conversation: conv, role: "user", content: "test")
    conv.reload

    assert conv.last_activity_at > old_time
  end
end
