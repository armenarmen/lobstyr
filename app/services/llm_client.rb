class LlmClient
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class ProviderError < Error; end

  def self.chat(model:, system: nil, messages:, tools: nil, config: {}, stream: nil)
    model_config = resolve_model(model)
    provider = build_provider(model_config)
    provider.chat(
      model_id: model_config[:model_id],
      system: system,
      messages: messages,
      tools: tools,
      config: config,
      stream: stream
    )
  end

  def self.resolve_model(model_key)
    lobstyr_config = Rails.application.config.lobstyr
    models = lobstyr_config[:models] || {}
    model_entry = models[model_key.to_sym]

    raise ConfigurationError, "Unknown model: #{model_key}. Available: #{models.keys.join(', ')}" unless model_entry

    {
      provider: model_entry[:provider].to_s,
      model_id: model_entry[:model_id].to_s
    }
  end

  def self.build_provider(model_config)
    case model_config[:provider]
    when "anthropic"
      LlmClient::Anthropic.new
    when "openai"
      LlmClient::OpenAi.new
    when "ollama"
      LlmClient::Ollama.new
    else
      raise ConfigurationError, "Unknown provider: #{model_config[:provider]}"
    end
  end
end
