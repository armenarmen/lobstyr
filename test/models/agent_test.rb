require "test_helper"

class AgentTest < ActiveSupport::TestCase
  test "validates name presence" do
    agent = Agent.new(name: nil)
    assert_not agent.valid?
    assert_includes agent.errors[:name], "can't be blank"
  end

  test "has correct autonomy levels" do
    assert_equal({ "full" => 0, "supervised" => 1, "locked" => 2 }, Agent.autonomy_levels)
  end

  test "default agent is supervised" do
    agent = agents(:default)
    assert agent.supervised?
  end

  test "full autonomy agent" do
    agent = agents(:full_autonomy)
    assert agent.full?
  end

  test "locked agent" do
    agent = agents(:locked)
    assert agent.locked?
  end

  test "has many associations" do
    agent = agents(:default)
    assert_respond_to agent, :conversations
    assert_respond_to agent, :memories
    assert_respond_to agent, :skills
    assert_respond_to agent, :channels
    assert_respond_to agent, :tool_approvals
  end

  test "destroys dependent records" do
    agent = agents(:default)
    assert_difference "Conversation.count", -agent.conversations.count do
      assert_difference "Memory.count", -agent.memories.count do
        agent.destroy
      end
    end
  end
end
