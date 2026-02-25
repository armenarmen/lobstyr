require "test_helper"

class ToolRegistryTest < ActiveSupport::TestCase
  test "finds tools by name" do
    assert_equal ShellTool, ToolRegistry.find("shell")
    assert_equal FileReadTool, ToolRegistry.find("file_read")
    assert_equal FileWriteTool, ToolRegistry.find("file_write")
    assert_equal WebFetchTool, ToolRegistry.find("web_fetch")
    assert_equal WebSearchTool, ToolRegistry.find("web_search")
    assert_equal MemoryTool, ToolRegistry.find("memory")
    assert_equal SendMessageTool, ToolRegistry.find("send_message")
  end

  test "returns nil for unknown tool" do
    assert_nil ToolRegistry.find("unknown_tool")
  end

  test "all_schemas returns array of schemas" do
    schemas = ToolRegistry.all_schemas
    assert schemas.is_a?(Array)
    assert schemas.length == ToolRegistry::TOOLS.length

    schemas.each do |schema|
      assert schema[:name].present?
      assert schema[:description].present?
      assert schema[:input_schema].present?
    end
  end

  test "all tools have valid schema" do
    ToolRegistry::TOOLS.each do |tool|
      assert tool.tool_name.present?, "#{tool.name} missing tool_name"
      assert tool.description.present?, "#{tool.name} missing description"
      assert tool.input_schema.is_a?(Hash), "#{tool.name} missing input_schema"
      assert tool.schema.is_a?(Hash), "#{tool.name} schema not a hash"
    end
  end

  test "all tools have default_permission" do
    ToolRegistry::TOOLS.each do |tool|
      perm = tool.default_permission
      assert_includes [ :allow, :ask, :deny ], perm, "#{tool.name} has invalid default_permission: #{perm}"
    end
  end
end
