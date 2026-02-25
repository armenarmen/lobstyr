class MemoryTool < BaseTool
  def self.description
    "Save or update a memory. Use a key to create updateable memories, or omit it for append-only notes. Categories help organize memories (e.g., 'preference', 'fact', 'task', 'note')."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        content: {
          type: "string",
          description: "The memory content to save"
        },
        category: {
          type: "string",
          description: "Category for the memory (e.g., preference, fact, task, note)"
        },
        key: {
          type: "string",
          description: "Optional unique key for upserting. If provided and a memory with this key exists, it will be updated."
        }
      },
      required: [ "content" ]
    }
  end

  def execute(input)
    agent = Current.agent
    return "Error: no active agent" unless agent

    content = input["content"] || input[:content]
    category = input["category"] || input[:category]
    key = input["key"] || input[:key]

    if key.present?
      memory = agent.memories.find_or_initialize_by(key: key)
      memory.update!(content: content, category: category, last_accessed_at: Time.current)
      "Memory saved with key '#{key}'"
    else
      agent.memories.create!(content: content, category: category, last_accessed_at: Time.current)
      "Memory saved"
    end
  rescue => e
    "Error saving memory: #{e.message}"
  end
end
