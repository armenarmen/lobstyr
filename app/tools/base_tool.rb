class BaseTool
  class << self
    def tool_name
      name.underscore.delete_suffix("_tool").split("/").last
    end

    def description
      raise NotImplementedError
    end

    def input_schema
      raise NotImplementedError
    end

    def default_permission
      :allow
    end

    def schema
      {
        name: tool_name,
        description: description,
        input_schema: input_schema
      }
    end
  end

  def execute(input)
    raise NotImplementedError
  end
end
