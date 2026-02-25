class LlmClient::Response
  attr_reader :stop_reason, :content_blocks, :usage

  def initialize(stop_reason:, content_blocks:, usage: {})
    @stop_reason = stop_reason
    @content_blocks = content_blocks
    @usage = usage
  end

  def text
    content_blocks
      .select { |b| b[:type] == "text" }
      .map { |b| b[:text] }
      .join
  end

  def tool_use_blocks
    content_blocks.select { |b| b[:type] == "tool_use" }
  end

  def tool_use?
    tool_use_blocks.any?
  end
end
