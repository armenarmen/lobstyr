class MemorySearchTool < BaseTool
  def self.description
    "Search your memories for relevant information. Returns matching memories by keyword."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        query: {
          type: "string",
          description: "The search query to find relevant memories"
        },
        category: {
          type: "string",
          description: "Optional category filter"
        }
      },
      required: [ "query" ]
    }
  end

  def execute(input)
    agent = Current.agent
    return "Error: no active agent" unless agent

    query = input["query"] || input[:query]
    category = input["category"] || input[:category]

    memories = agent.memories.search(query)
    memories = memories.by_category(category) if category.present?
    memories = memories.limit(20)

    if memories.any?
      memories.map do |m|
        m.update_column(:last_accessed_at, Time.current)
        "- [#{m.category}]#{m.key ? " (#{m.key})" : ""}: #{m.content}"
      end.join("\n")
    else
      "No memories found for: #{query}"
    end
  rescue => e
    "Error searching memories: #{e.message}"
  end
end
