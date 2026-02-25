class ToolRegistry
  TOOLS = [
    ShellTool,
    FileReadTool,
    FileWriteTool,
    WebFetchTool,
    WebSearchTool,
    MemoryTool,
    MemorySearchTool,
    SendMessageTool
  ].freeze

  def self.find(name)
    TOOLS.find { |t| t.tool_name == name.to_s }
  end

  def self.all_schemas
    TOOLS.map(&:schema)
  end

  def self.enabled_schemas_for(_agent)
    all_schemas
  end
end
