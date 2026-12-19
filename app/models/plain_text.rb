# Converts a plain text file to HTML. Pandoc can't read plain text, and reading it as Markdown would turn
# indented paragraphs into code and stray asterisks into italics.
module PlainText
  BYTE_ORDER_MARK = "\uFEFF"

  # A blank line starts a new paragraph, and a single line break becomes <br>.
  def self.to_html(document)
    text = ERB::Util.html_escape(decode(document).delete_prefix(BYTE_ORDER_MARK))
    # Everything is escaped already, so there's nothing to sanitize.
    ApplicationController.helpers.simple_format(text, {}, sanitize: false).to_str
  end

  # Text files don't say how they're encoded. It's nearly always UTF-8, or Windows-1252 from older programs.
  def self.decode(document)
    text = document.dup.force_encoding(Encoding::UTF_8)
    return text if text.valid_encoding?

    text.encode(Encoding::UTF_8, Encoding::Windows_1252, undef: :replace)
  end

  private_class_method :decode
end
