require "test_helper"

class ModelRouterTest < ActiveSupport::TestCase
  test "returns primary model for highly complex queries" do
    agent = agents(:default)
    conv = conversations(:long_chat)

    # Add enough messages to make it a "long conversation" (>20)
    25.times do |i|
      conv.messages.create!(role: "user", content: "Message #{i}")
    end

    # Add a complex message with code + technical keywords + long input
    conv.messages.create!(
      role: "user",
      content: "Please implement a full OAuth2 authentication system with the following:\n" +
               ("x" * 2001) + "\n" +
               "```ruby\nclass Auth\nend\n```\nAlso refactor the existing auth module."
    )

    model = ModelRouter.select_model(agent: agent, conversation: conv)
    assert_equal agent.primary_model, model
  end

  test "returns primary model when no messages" do
    agent = agents(:default)
    conv = agent.conversations.create!(
      channel_type: "web",
      last_activity_at: Time.current
    )

    model = ModelRouter.select_model(agent: agent, conversation: conv)
    assert_equal agent.primary_model, model
  end

  test "returns a model for simple messages" do
    agent = agents(:default)
    conv = conversations(:web_chat)

    model = ModelRouter.select_model(agent: agent, conversation: conv)
    assert model.present?
  end
end
