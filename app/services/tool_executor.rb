class ToolExecutor
  class ToolNotFoundError < StandardError; end

  def self.execute(tool_name, input)
    tool_class = ToolRegistry.find(tool_name)
    raise ToolNotFoundError, "Unknown tool: #{tool_name}" unless tool_class

    Rails.logger.info("[ToolExecutor] Executing #{tool_name} with: #{input.to_json.truncate(200)}")

    tool = tool_class.new
    result = tool.execute(input)

    Rails.logger.info("[ToolExecutor] #{tool_name} result: #{result.to_s.truncate(200)}")
    result.to_s
  rescue ToolNotFoundError
    "Unknown tool: #{tool_name}"
  rescue => e
    Rails.logger.error("[ToolExecutor] #{tool_name} error: #{e.message}")
    "Error executing #{tool_name}: #{e.message}"
  end
end
