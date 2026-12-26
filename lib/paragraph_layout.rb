# Keeps a paragraph's alignment and indent, which Pandoc drops. Before Pandoc reads the text, a mark goes at the start of each
# paragraph that has either. Afterwards the marks come out, and the paragraphs get a class instead.
module ParagraphLayout
  # Half inches, as word processors count them: 5 inches at most, on a page with 6.5 of text.
  MOST_INDENT = 10
  INDENTS = (1..MOST_INDENT).map { |steps| "indented-#{steps}" }
  # An indent of the first line alone, as in most novels. It's one size, and a paragraph can have both kinds.
  FIRST_LINE = "first-line-indented"
  CLASSES = [ "text-center", "text-right", *INDENTS, FIRST_LINE, *INDENTS.map { |indent| "#{indent} #{FIRST_LINE}" } ]

  # Each of these has a mark: this character or one after it, which Unicode keeps free for uses like this.
  FIRST_MARK = 0xE5C0
  MARK = /[#{[ FIRST_MARK ].pack("U")}-#{[ FIRST_MARK + CLASSES.size - 1 ].pack("U")}]/

  # The code of a paragraph's mark, or nil if it doesn't need one. Indents are in twips, 1,440 to an inch. In a hanging
  # indent, the first line starts further left, so that's where the paragraph goes.
  def self.mark(alignment, left: 0, first_line: 0)
    steps = ((left + [ first_line, 0 ].min) / 720.0).round
    name = "text-#{alignment}" if alignment.in?(%w[ center right ])
    name ||= [ (INDENTS[[ steps, MOST_INDENT ].min - 1] if steps.positive?), (FIRST_LINE if first_line.positive?) ].compact.join(" ").presence
    FIRST_MARK + CLASSES.index(name) if name
  end

  # Swaps the marks for classes. A list or a quote is indented already, so it doesn't get one, and a paragraph with nothing in
  # it but a mark was a blank line.
  def self.apply(html)
    return html unless html.match?(MARK)

    document = Nokogiri::HTML5.fragment(html)
    document.xpath(".//text()").each do |text|
      mark = text.content[MARK] or next
      text.content = text.content.gsub(MARK, "")
      block = text.ancestors.find { |node| node.name.match?(/\A(p|h[1-6]|td|th|li|blockquote)\z/) } or next

      if block.name == "p" && block.text.blank? && block.at_css("img, br").nil?
        block.unlink
      elsif [ block, *block.ancestors ].none? { |node| node.name.in?(%w[ li blockquote ]) }
        block["class"] ||= CLASSES[mark.ord - FIRST_MARK]
      end
    end
    document.to_html
  end
end
