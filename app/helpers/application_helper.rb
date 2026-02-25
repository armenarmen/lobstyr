module ApplicationHelper
  def render_markdown(text)
    return "" if text.blank?

    renderer = Redcarpet::Render::HTML.new(
      hard_wrap: true,
      link_attributes: { target: "_blank", rel: "noopener" }
    )
    markdown = Redcarpet::Markdown.new(renderer,
      autolink: true,
      fenced_code_blocks: true,
      tables: true,
      strikethrough: true,
      no_intra_emphasis: true
    )
    sanitize(markdown.render(text))
  end

  def message_classes(message)
    case message.role
    when "user"
      "bg-indigo-600 text-white"
    when "assistant"
      "bg-gray-100 dark:bg-gray-700 text-gray-900 dark:text-white"
    when "tool"
      "bg-amber-50 dark:bg-amber-900/20 text-amber-900 dark:text-amber-200 border border-amber-200 dark:border-amber-800"
    else
      "bg-gray-100 dark:bg-gray-700"
    end
  end
end
