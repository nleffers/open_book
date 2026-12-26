# Splits a manuscript's HTML into chapters, as a list of titles and text. Uses the first of these it finds:
# the headings the contents page links to, headings with names like "Chapter 1", the biggest heading used
# more than once, typed lines like "Chapter 1", a single heading. Otherwise it's all one chapter.
#
# A play's chapters are acts, so it looks for "Act 1" instead. A screenplay's are scenes, and a comic's are pages.
#
# The contents page and blank headings are left out, and so are blank lines at the start or end of a chapter.
# A prologue is a chapter of its own, if it's marked as one. Any other text before the first chapter goes at
# the start of it.
class ManuscriptSplitter
  DIGITS = "one|two|three|four|five|six|seven|eight|nine"
  TEENS = "ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen"
  TENS = "twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety"
  NUMBER = /\d{1,3}|[ivxlc]+|(?:#{TENS})(?:[ -](?:#{DIGITS}))?|#{TEENS}|#{DIGITS}/i
  NAMED = /prologue|epilogue|foreword|preface|introduction|interlude|afterword/i

  # "Chapter 1", "CHAPTER IV. The Storm" or "Epilogue", but not "Chapter one was the hardest to write."
  REST = /\s?[.:—–\-\]].*|\s[“"‘A-Z0-9].*/
  CHAPTER_LINE = /\A(?:(?i:chapter)\s(?:#{NUMBER})\b(?:#{REST})?|#{NAMED}\.?(?:\s?[:—–-].*)?)\z/
  LINES = Hash.new(CHAPTER_LINE).merge(
    # Or "ACT ONE, SCENE TWO".
    "act" => /\A(?i:act)\s(?:#{NUMBER})\b(?:#{REST}|,\s(?i:scene)\b.*)?\z/,
    # Or a screenplay's "INT. LIGHTHOUSE - NIGHT", which can have a number in front.
    "scene" => /\A(?:(?i:scene)\s(?:#{NUMBER})\b(?:#{REST})?|(?:\d{1,3}[A-Z]?\.?\s+)?(?i:int|ext|int\.?\/ext|i\/e)\.\s*\S.*)\z/,
    # Or "PAGE ONE (four panels)".
    "page" => /\A(?i:page)\s(?:#{NUMBER})\b(?:#{REST}|\s\(.*)?\z/,
    # Never, because any short line could be part of a poem. Only headings start one.
    "poem" => /(?!)/
  )
  PROLOGUE = /\A(?:prologue|chapter 0)\.?(?:\s?[:—–-].*)?\z/i
  EPILOGUE = /\Aepilogue\.?(?:\s?[:—–-].*)?\z/i
  CONTENTS = /\A(?:table of )?contents\.?\z/i

  def initialize(html, unit: "chapter")
    @line = LINES[unit]
    document = Nokogiri::HTML5.fragment(html)
    @footnotes = take_footnotes(document)
    @nodes = document.children.reject { |node| node.text.blank? && node.name != "hr" && !blank_line?(node) }
    @links, @nodes = @nodes.partition { |node| contents_line?(node) }
    @nodes = @nodes.reject { |node| contents_title?(node) } if @links.any?
  end

  # Each chapter's attributes, in order: its title, which is nil if it has none, and its HTML.
  def chapters
    front, sections = split
    sections = [ [ nil, [] ] ] if sections.empty?
    sections.first.last.unshift(*front)
    sections.map { |title, nodes| { title:, body_html: trim(nodes).map(&:to_html).join + footnotes_for(nodes) } }
  end

  private
    def text_of(node) = node.text.squish
    def level_of(node) = node.name[/\Ah([1-6])\z/, 1]&.to_i

    # A blank line in a pasted manuscript, which can be a scene break. An empty paragraph without a <br> has no height.
    def blank_line?(node) = node.name == "p" && node.text.blank? && node.at_css("br").present?

    def trim(nodes)
      nodes.drop_while { |node| blank_line?(node) }.reverse.drop_while { |node| blank_line?(node) }.reverse
    end

    # The text before the first chapter, and then each chapter's title and text.
    def split
      level = chapter_level
      return split_by_heading(level) if level

      front, sections = split_by_line
      return [ front, sections ] if sections.any?

      heading = @nodes.find { |node| level_of(node) }
      heading ? split_by_heading(level_of(heading)) : [ @nodes, [] ]
    end

    # The level of heading the chapters use.
    def chapter_level
      headings = @nodes.select { |node| level_of(node) }
      targets = @links.flat_map { |node| internal_links(node).map { |link| link["href"].delete_prefix("#") } }.to_set

      most_common_level(headings.select { |node| targets.include?(node["id"]) }) ||
        most_common_level(headings.select { |node| text_of(node).match?(@line) }) ||
        headings.map { |node| level_of(node) }.tally.select { |_, count| count > 1 }.keys.min
    end

    def most_common_level(headings)
      headings.map { |node| level_of(node) }.tally.max_by(&:last)&.first
    end

    # A bigger heading, such as "Part Two", goes with the chapter after it.
    def split_by_heading(level)
      front, sections, waiting = [], [], []

      @nodes.each do |node|
        if level_of(node) == level || (sections.empty? && prologue?(node))
          sections << [ text_of(node), waiting ]
          waiting = []
        elsif sections.any? && (waiting.any? || level_of(node)&.<(level))
          waiting << node
        else
          (sections.last&.last || front) << node
        end
      end

      (sections.last&.last || front).concat(waiting)
      [ front, sections ]
    end

    def split_by_line
      front, sections = [], []

      @nodes.each do |node|
        if chapter_line?(node)
          sections << [ text_of(node), [] ]
        else
          (sections.last&.last || front) << node
        end
      end

      [ front, sections ]
    end

    def chapter_line?(node)
      node.name == "p" && text_of(node).match?(@line)
    end

    # Whatever the chapters use, the prologue could be any heading, or a typed line.
    def prologue?(node)
      (level_of(node) || node.name == "p") && text_of(node).match?(PROLOGUE)
    end

    # A line, or a list, that's nothing but links to other places in the document.
    def contents_line?(node)
      return false unless node.name.in?(%w[ p ul ol ])

      links = internal_links(node)
      links.any? && links.map(&:text).join.gsub(/\s/, "") == node.text.gsub(/\s/, "")
    end

    def contents_title?(node)
      (node.name == "p" || level_of(node)) && text_of(node).match?(CONTENTS)
    end

    def internal_links(node)
      node.css("a[href^='#']").reject { |link| link["href"].match?(ManuscriptHtml::Scrubber::FOOTNOTE_LINK) }
    end

    # Pandoc puts every footnote in one list at the end of the document. Takes them out, by ID.
    def take_footnotes(document)
      items = document.css("section > ol > li[id^='fn']")
      items.map { |item| item.parent.parent }.uniq.each(&:unlink)
      items.to_h { |item| [ item["id"], item ] }
    end

    # The footnotes that belong to this text, with the numbers they had in the whole manuscript.
    def footnotes_for(nodes)
      return "" if @footnotes.empty?

      links = nodes.flat_map { |node| node.css("a[id^='fnref']").to_a }
      footnotes = links.filter_map { |link| @footnotes[link["href"].to_s.delete_prefix("#")] }.uniq
      return "" if footnotes.empty?

      %(<section><hr><ol start="#{footnotes.first["id"].delete_prefix("fn").to_i}">#{footnotes.map(&:to_html).join}</ol></section>)
    end
end
