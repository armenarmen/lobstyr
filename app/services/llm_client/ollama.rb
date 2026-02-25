class LlmClient::Ollama < LlmClient::OpenAi
  private

  def build_client
    base_url = provider_config[:base_url] || "http://localhost:11434"

    ::OpenAI::Client.new(
      access_token: "ollama",
      uri_base: "#{base_url}/v1"
    )
  end

  def provider_config
    Rails.application.config.lobstyr.dig(:providers, :ollama) || {}
  end
end
