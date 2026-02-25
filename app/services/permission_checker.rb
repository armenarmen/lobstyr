class PermissionChecker
  SAFE_COMMANDS = %w[ls cat head tail wc echo date pwd whoami hostname uname which file stat].freeze

  DANGEROUS_PATTERNS = [
    /\brm\s+-rf\b/,
    /\bsudo\b/,
    /\bchmod\b.*777/,
    /\bchown\b/,
    /\bmkfs\b/,
    /\bdd\s+if=/,
    />\s*\/dev\//,
    /\bkill\s+-9/,
    /\bshutdown\b/,
    /\breboot\b/
  ].freeze

  def self.check(agent:, tool_name:, input: {})
    new(agent: agent, tool_name: tool_name, input: input).check
  end

  def initialize(agent:, tool_name:, input: {})
    @agent = agent
    @tool_name = tool_name.to_s
    @input = input
  end

  def check
    # 1. Autonomy level
    return :deny if @agent.locked?

    # 2. Explicit ToolApproval records (override everything)
    approval = find_matching_approval
    return approval.decision.to_sym if approval

    # 3. Full autonomy allows everything (after explicit overrides)
    return :allow if @agent.full?

    # 4. Shell safety check
    if @tool_name == "shell"
      return check_shell_safety
    end

    # 5. Supervised: check tool defaults
    if @agent.supervised?
      return :ask if tool_requires_approval?
    end

    # 6. Tool default permission
    tool_class = ToolRegistry.find(@tool_name)
    return :allow unless tool_class

    tool_class.default_permission
  end

  private

  def tool_requires_approval?
    tool_class = ToolRegistry.find(@tool_name)
    return true unless tool_class

    tool_class.default_permission != :allow
  end

  def find_matching_approval
    approvals = @agent.tool_approvals.where(tool_name: @tool_name)

    # Try pattern match first
    command = @input["command"] || @input[:command] || ""
    approvals.each do |approval|
      if approval.pattern.blank? || command.match?(Regexp.new(approval.pattern, Regexp::IGNORECASE))
        return approval
      end
    end

    nil
  end

  def check_shell_safety
    command = @input["command"] || @input[:command] || ""
    base_command = command.split(/\s|;|&&|\|/).first&.strip

    # Check denied paths in full command
    denied_paths = Rails.application.config.lobstyr.dig(:security, :denied_paths) || []
    denied_paths.each do |path|
      return :deny if command.include?(path.to_s)
    end

    # Check dangerous patterns
    DANGEROUS_PATTERNS.each do |pattern|
      return :deny if command.match?(pattern)
    end

    # Safe commands can run freely
    return :allow if base_command.in?(SAFE_COMMANDS)

    # Default: ask for approval
    :ask
  end
end
