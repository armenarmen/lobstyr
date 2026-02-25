require "test_helper"

class PermissionCheckerTest < ActiveSupport::TestCase
  test "locked agent denies everything" do
    agent = agents(:locked)
    result = PermissionChecker.check(agent: agent, tool_name: "file_read", input: { path: "/tmp/test" })
    assert_equal :deny, result
  end

  test "full autonomy allows everything after explicit overrides" do
    agent = agents(:full_autonomy)
    result = PermissionChecker.check(agent: agent, tool_name: "file_write", input: { path: "/tmp/test" })
    assert_equal :allow, result
  end

  test "explicit allow approval overrides default" do
    agent = agents(:default)
    result = PermissionChecker.check(agent: agent, tool_name: "shell", input: { command: "git status" })
    assert_equal :allow, result
  end

  test "explicit deny approval overrides default" do
    agent = agents(:default)
    result = PermissionChecker.check(agent: agent, tool_name: "shell", input: { command: "rm -rf /tmp/stuff" })
    assert_equal :deny, result
  end

  test "safe shell commands allowed in supervised mode" do
    agent = agents(:default)
    PermissionChecker::SAFE_COMMANDS.each do |cmd|
      result = PermissionChecker.check(agent: agent, tool_name: "shell", input: { command: cmd })
      # May be :allow from approval or from safe commands
      assert_includes [ :allow ], result, "Expected '#{cmd}' to be allowed"
    end
  end

  test "dangerous shell patterns denied" do
    agent = agents(:default)
    dangerous = [ "sudo apt install", "dd if=/dev/zero of=/dev/sda", "shutdown -h now" ]
    dangerous.each do |cmd|
      result = PermissionChecker.check(agent: agent, tool_name: "shell", input: { command: cmd })
      assert_equal :deny, result, "Expected '#{cmd}' to be denied"
    end
  end

  test "unknown shell commands require approval in supervised mode" do
    agent = agents(:default)
    result = PermissionChecker.check(agent: agent, tool_name: "shell", input: { command: "npm install" })
    assert_equal :ask, result
  end

  test "tools with allow default are allowed in supervised mode" do
    agent = agents(:default)
    # file_read has default_permission :allow, and there's an explicit allow approval
    result = PermissionChecker.check(agent: agent, tool_name: "file_read", input: { path: "/tmp/test" })
    assert_equal :allow, result
  end

  test "tools with ask default require approval in supervised mode" do
    agent = agents(:default)
    result = PermissionChecker.check(agent: agent, tool_name: "file_write", input: { path: "/tmp/test" })
    assert_equal :ask, result
  end
end
