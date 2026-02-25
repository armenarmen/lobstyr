class ShellTool < BaseTool
  TIMEOUT = 30

  def self.description
    "Execute a shell command on the host system. Use for running scripts, installing packages, checking system status, etc."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        command: {
          type: "string",
          description: "The shell command to execute"
        },
        working_directory: {
          type: "string",
          description: "Optional working directory for the command"
        }
      },
      required: [ "command" ]
    }
  end

  def self.default_permission
    :ask
  end

  def execute(input)
    command = input["command"] || input[:command]
    working_dir = input["working_directory"] || input[:working_directory]

    validate_command!(command)

    opts = {}
    opts[:chdir] = working_dir if working_dir.present?

    stdout, stderr, status = nil
    Timeout.timeout(TIMEOUT) do
      stdout, stderr, status = Open3.capture3(command, **opts)
    end

    output = stdout.presence || ""
    output += "\nSTDERR: #{stderr}" if stderr.present?
    output += "\nExit code: #{status.exitstatus}"
    output.truncate(10_000)
  rescue Timeout::Error
    "Command timed out after #{TIMEOUT} seconds"
  rescue => e
    "Error: #{e.message}"
  end

  private

  def validate_command!(command)
    config = Rails.application.config.lobstyr

    # Check blocked commands
    blocked = config.dig(:security, :blocked_commands) || []
    blocked.each do |pattern|
      if command.include?(pattern)
        raise "Blocked command pattern: #{pattern}"
      end
    end

    # Check denied paths in full command
    denied = config.dig(:security, :denied_paths) || []
    denied.each do |path|
      if command.include?(path.to_s)
        raise "Command references denied path: #{path}"
      end
    end
  end
end
