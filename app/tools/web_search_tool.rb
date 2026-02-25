class WebSearchTool < BaseTool
  def self.description
    "Search the web for information. Returns a list of relevant results with titles, URLs, and snippets."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        query: {
          type: "string",
          description: "The search query"
        }
      },
      required: [ "query" ]
    }
  end

  def execute(input)
    query = input["query"] || input[:query]

    # Use DuckDuckGo HTML search as default (no API key needed)
    search_duckduckgo(query)
  rescue => e
    "Search error: #{e.message}"
  end

  private

  def search_duckduckgo(query)
    conn = Faraday.new do |f|
      f.options.timeout = 10
      f.response :follow_redirects, limit: 3
    end

    response = conn.get("https://html.duckduckgo.com/html/", q: query)
    parse_duckduckgo_results(response.body)
  end

  def parse_duckduckgo_results(html)
    doc = Nokogiri::HTML(html)
    results = doc.css(".result").first(5).map do |result|
      title = result.css(".result__title")&.text&.strip
      snippet = result.css(".result__snippet")&.text&.strip
      url = result.css(".result__url")&.text&.strip
      "**#{title}**\n#{url}\n#{snippet}" if title.present?
    end.compact

    return "No results found." if results.empty?

    results.join("\n\n---\n\n")
  end
end
