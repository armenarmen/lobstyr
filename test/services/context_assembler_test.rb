require "test_helper"

class ContextAssemblerTest < ActiveSupport::TestCase
  setup do
    @agent = agents(:default)
    @conversation = conversations(:web_chat)
    @assembler = ContextAssembler.new(agent: @agent, conversation: @conversation)
  end

  test "system_prompt includes soul" do
    prompt = @assembler.system_prompt
    assert_includes prompt, @agent.soul
  end

  test "system_prompt includes current date" do
    prompt = @assembler.system_prompt
    assert_match(/\d{4}-\d{2}-\d{2}/, prompt)
  end

  test "system_prompt includes memories" do
    prompt = @assembler.system_prompt
    assert_includes prompt, "Memories"
    assert_includes prompt, "Armen"
  end

  test "system_prompt includes tool instructions" do
    prompt = @assembler.system_prompt
    assert_includes prompt, "Tool Usage"
  end

  test "messages returns formatted conversation history" do
    messages = @assembler.messages
    assert messages.is_a?(Array)
  end

  test "tool_schemas returns array" do
    schemas = @assembler.tool_schemas
    assert schemas.is_a?(Array)
    assert schemas.length > 0
  end
end
