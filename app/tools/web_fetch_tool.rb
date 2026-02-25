class WebFetchTool < BaseTool
  TIMEOUT = 15
  MAX_REDIRECTS = 5
  MAX_BODY_SIZE = 500_000

  # Private/loopback/link-local IP ranges for SSRF protection
  BLOCKED_IP_RANGES = [
    IPAddr.new("127.0.0.0/8"),
    IPAddr.new("10.0.0.0/8"),
    IPAddr.new("172.16.0.0/12"),
    IPAddr.new("192.168.0.0/16"),
    IPAddr.new("169.254.0.0/16"),
    IPAddr.new("0.0.0.0/8"),
    IPAddr.new("::1/128"),
    IPAddr.new("fc00::/7"),
    IPAddr.new("fe80::/10")
  ].freeze

  def self.description
    "Fetch the content of a web page at the given URL and return it as text."
  end

  def self.input_schema
    {
      type: "object",
      properties: {
        url: {
          type: "string",
          description: "The URL to fetch"
        }
      },
      required: [ "url" ]
    }
  end

  def execute(input)
    url = input["url"] || input[:url]

    validate_url!(url)

    conn = Faraday.new do |f|
      f.options.timeout = TIMEOUT
      f.options.open_timeout = TIMEOUT
      f.response :follow_redirects, limit: MAX_REDIRECTS
    end

    response = conn.get(url)
    body = response.body.to_s.truncate(MAX_BODY_SIZE)

    if response.headers["content-type"]&.include?("text/html")
      HtmlToText.convert(body).truncate(30_000)
    else
      body.truncate(30_000)
    end
  rescue Faraday::TimeoutError
    "Request timed out after #{TIMEOUT} seconds"
  rescue => e
    "Error fetching URL: #{e.message}"
  end

  private

  def validate_url!(url)
    uri = URI.parse(url)
    raise "Invalid URL scheme: #{uri.scheme}" unless uri.scheme.in?(%w[http https])

    # Resolve hostname and check for SSRF
    addresses = Addrinfo.getaddrinfo(uri.host, nil, nil, :STREAM)
    addresses.each do |addr|
      ip = IPAddr.new(addr.ip_address)
      if BLOCKED_IP_RANGES.any? { |range| range.include?(ip) }
        raise "SSRF protection: #{uri.host} resolves to blocked IP range"
      end
    end
  rescue URI::InvalidURIError
    raise "Invalid URL: #{url}"
  end
end
