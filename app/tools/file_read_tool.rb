class FileReadTool < BaseTool
  def self.description
    "Read the contents of a file at the given path."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        path: {
          type: "string",
          description: "The file path to read"
        }
      },
      required: [ "path" ]
    }
  end

  def execute(input)
    path = input["path"] || input[:path]
    validated_path = PathValidator.validate!(path)

    unless File.exist?(validated_path)
      return "File not found: #{path}"
    end

    content = File.read(validated_path)
    content.truncate(50_000)
  rescue PathValidator::PathDeniedError => e
    e.message
  rescue => e
    "Error reading file: #{e.message}"
  end
end
