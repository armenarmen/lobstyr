class HtmlToText
  STRIP_TAGS = %w[script style nav footer header aside].freeze

  def self.convert(html)
    new(html).convert
  end

  def initialize(html)
    @html = html
  end

  def convert
    return "" if @html.blank?

    doc = Nokogiri::HTML(@html)

    # Remove unwanted elements
    STRIP_TAGS.each { |tag| doc.css(tag).remove }

    # Extract text content
    text = doc.css("body").text
    text = doc.text if text.blank?

    # Clean up whitespace
    text.gsub(/[ \t]+/, " ")
        .gsub(/\n{3,}/, "\n\n")
        .strip
  end
end
