class FileWriteTool < BaseTool
  def self.description
    "Write content to a file at the given path. Creates the file if it doesn't exist, overwrites if it does."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        path: {
          type: "string",
          description: "The file path to write to"
        },
        content: {
          type: "string",
          description: "The content to write to the file"
        }
      },
      required: [ "path", "content" ]
    }
  end

  def self.default_permission
    :ask
  end

  def execute(input)
    path = input["path"] || input[:path]
    content = input["content"] || input[:content]

    validated_path = PathValidator.validate!(path)

    # Ensure directory exists
    FileUtils.mkdir_p(File.dirname(validated_path))

    File.write(validated_path, content)
    "Written #{content.length} bytes to #{path}"
  rescue PathValidator::PathDeniedError => e
    e.message
  rescue => e
    "Error writing file: #{e.message}"
  end
end
