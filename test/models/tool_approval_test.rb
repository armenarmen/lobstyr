require "test_helper"

class ToolApprovalTest < ActiveSupport::TestCase
  test "validates tool_name presence" do
    approval = ToolApproval.new(agent: agents(:default), decision: "allow")
    assert_not approval.valid?
    assert_includes approval.errors[:tool_name], "can't be blank"
  end

  test "validates decision presence" do
    approval = ToolApproval.new(agent: agents(:default), tool_name: "shell")
    assert_not approval.valid?
    assert_includes approval.errors[:decision], "can't be blank"
  end

  test "validates decision inclusion" do
    approval = ToolApproval.new(agent: agents(:default), tool_name: "shell", decision: "maybe")
    assert_not approval.valid?
    assert_includes approval.errors[:decision], "is not included in the list"
  end

  test "valid decisions" do
    %w[allow deny ask].each do |decision|
      approval = ToolApproval.new(agent: agents(:default), tool_name: "shell", decision: decision)
      assert approval.valid?, "Expected decision '#{decision}' to be valid"
    end
  end
end
