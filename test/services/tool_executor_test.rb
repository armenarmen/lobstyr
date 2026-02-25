require "test_helper"

class ToolExecutorTest < ActiveSupport::TestCase
  test "returns error message for unknown tool" do
    result = ToolExecutor.execute("nonexistent_tool", {})
    assert_match "Unknown tool", result
  end

  test "executes file_read tool" do
    # Use a path within Rails.root (allowed path)
    path = Rails.root.join("tmp", "test_read_#{SecureRandom.hex(4)}.txt").to_s
    File.write(path, "Hello from test!")

    result = ToolExecutor.execute("file_read", { "path" => path })
    assert_match "Hello from test!", result
  ensure
    FileUtils.rm_f(path)
  end

  test "executes file_write tool" do
    path = Rails.root.join("tmp", "test_write_#{SecureRandom.hex(4)}.txt").to_s

    result = ToolExecutor.execute("file_write", { "path" => path, "content" => "Test content" })
    assert_match "Written", result
    assert_equal "Test content", File.read(path)
  ensure
    FileUtils.rm_f(path)
  end

  test "returns error for denied path" do
    result = ToolExecutor.execute("file_read", { "path" => "/etc/shadow" })
    assert_match "denied", result.downcase
  end
end
