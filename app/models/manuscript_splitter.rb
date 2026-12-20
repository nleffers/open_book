# Finds the chapters in an upload's HTML. There's often more than one way to split a manuscript, so this
# picks the likeliest, and the writer can choose another. A way is "h1" to "h6" for a level of heading,
# "lines" for typed lines such as "Chapter 1", or "whole" for one chapter.
#
# The contents page and blank headings are left out. Everything else ends up in a chapter, or in front:
# the text before the first chapter.
class ManuscriptSplitter
  # A heading or typed line, and the text under it. "Part Two" goes before the heading of the chapter after it.
  Section = Data.define(:title, :before, :heading, :after) do
    def nodes = before + after
    def nodes_with_heading = [ *before, heading, *after ].compact
    def word_count = ManuscriptSplitter.word_count(nodes)
    def opening_words = ManuscriptSplitter.opening_words(nodes)
  end

  DIGITS = "one|two|three|four|five|six|seven|eight|nine"
  TEENS = "ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen"
  TENS = "twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety"
  NUMBER = /\d{1,3}|[ivxlc]+|(?:#{TENS})(?:[ -](?:#{DIGITS}))?|#{TEENS}|#{DIGITS}/i
  NAMED = /prologue|epilogue|foreword|preface|introduction|interlude|afterword/i

  # "Chapter 1", "CHAPTER IV. The Storm" or "Epilogue", but not "Chapter one was the hardest to write."
  CHAPTER_LINE = /\A(?:(?i:chapter)\s(?:#{NUMBER})\b(?:\s?[.:—–\-\]].*|\s[“"‘A-Z0-9].*)?|#{NAMED}\.?(?:\s?[:—–-].*)?)\z/
  PART = /\A(?:part|book|volume|act)\b/i
  CONTENTS = /\A(?:table of )?contents\.?\z/i
  # The part of a chapter line that's the same in a typed contents page: "Chapter 4", without the title.
  CHAPTER_NAME = /\A(?:chapter\s(?:#{NUMBER})\b|#{NAMED})/i

  # Anything longer is ordinary text that was given a heading style, or that starts like a chapter.
  LONGEST_HEADING = 200
  LONGEST_LINE = 100

  # Enough for a line such as "Book the Second: The Golden Thread" between two lines of a contents page.
  MOST_WORDS_IN_CONTENTS = 20

  # A way that finds more than this isn't finding chapters.
  MOST_CHAPTERS = 1_000

  def self.word_count(nodes) = nodes.sum { |node| node.text.split.size }

  def self.opening_words(nodes)
    text = +""
    nodes.each { |node| text << node.text << " " if text.size < 200 }
    text.squish.truncate_words(20, omission: "…").truncate(200, omission: "…")
  end

  attr_reader :ways, :way, :chapters, :front

  def initialize(html, way: nil)
    document = Nokogiri::HTML5.fragment(html)
    @footnotes = take_footnotes(document)
    @nodes = document.children.reject { |node| node.text.blank? && node.name != "hr" }
    @links, @nodes = @nodes.partition { |node| contents_line?(node) }
    @nodes = @nodes.reject { |node| contents_title?(node) } if @links.any?

    @splits = find_splits
    @ways = @splits.transform_values { |split| split[:chapters].size }
    @way = @ways.key?(way) ? way : likeliest_way
    @front, @chapters = @splits[@way].values_at(:front, :chapters)
  end

  def left_out_contents?
    @links.any? || @splits[way][:left_out_contents]
  end

  # The text before the first chapter, and the chapters, once only these ones are kept. The text of any
  # other joins the chapter before it, heading included.
  def keep(indexes)
    front, kept = @front.dup, []

    chapters.each_with_index do |chapter, index|
      if index.in?(indexes)
        kept << chapter.with(after: chapter.after.dup)
      else
        (kept.last&.after || front).concat(chapter.nodes_with_heading)
      end
    end

    [ front, kept ]
  end

  # A chapter's HTML, with the footnotes that belong to it at the end.
  def html_for(section)
    html(section.before + footnote_marks(section.heading) + section.after)
  end

  def html(nodes)
    nodes.map(&:to_html).join + footnotes_for(nodes)
  end

  private
    def text_of(node) = node.text.squish
    def level_of(node) = node.name[/\Ah([1-6])\z/, 1]&.to_i

    def find_splits
      levels = @nodes.select { |node| chapter_heading?(node) }.map { |node| level_of(node) }.tally
      levels = levels.select { |_, count| count <= MOST_CHAPTERS }.keys.sort

      splits = levels.to_h { |level| [ "h#{level}", split_by_heading(level) ] }
      by_line = split_by_line
      splits["lines"] = by_line if by_line[:chapters].size.between?(1, MOST_CHAPTERS)
      splits["whole"] = { front: [], chapters: [ Section.new(title: nil, before: [], heading: nil, after: @nodes) ] }
      splits
    end

    def likeliest_way
      headings = @nodes.select { |node| chapter_heading?(node) && @splits.key?(node.name) }
      targets = @links.flat_map { |node| internal_links(node).map { |link| link["href"].delete_prefix("#") } }.to_set

      most_common(headings.select { |node| targets.include?(node["id"]) }) ||
        most_common(headings.select { |node| text_of(node).match?(CHAPTER_LINE) }) ||
        ways.find { |way, count| way.start_with?("h") && count > 1 }&.first ||
        (ways.key?("lines") ? "lines" : ways.keys.first)
    end

    def most_common(headings)
      headings.map(&:name).tally.max_by(&:last)&.first
    end

    def chapter_heading?(node)
      level_of(node) && text_of(node).size <= LONGEST_HEADING
    end

    def split_by_heading(level)
      front, chapters, waiting = [], [], nil

      @nodes.each do |node|
        if level_of(node) == level && chapter_heading?(node)
          chapters << section(node, before: waiting || [])
          waiting = nil
        elsif waiting || part_heading?(node, level, first: chapters.empty?)
          (waiting ||= []) << node
        else
          (chapters.last&.after || front) << node
        end
      end

      (chapters.last&.after || front).concat(waiting) if waiting
      { front:, chapters: }
    end

    # A bigger heading, such as "Part Two", goes with the chapter after it. Before the first chapter, it
    # could also be the book's title, which belongs in front.
    def part_heading?(node, level, first:)
      level_of(node)&.<(level) && (!first || text_of(node).match?(PART))
    end

    def split_by_line
      front, chapters = [], []

      @nodes.flat_map { |node| separate_lines(node) }.each do |node|
        if chapter_line?(node)
          chapters << section(node)
        else
          (chapters.last&.after || front) << node
        end
      end

      left_out_contents = take_typed_contents(front, chapters)
      { front:, chapters:, left_out_contents: }
    end

    def section(heading, before: [])
      Section.new(title: text_without_marks(heading), before:, heading:, after: [])
    end

    def chapter_line?(node)
      node.name == "p" && text_of(node).size <= LONGEST_LINE && text_of(node).match?(CHAPTER_LINE)
    end

    # Some programs leave no blank lines between paragraphs, so a whole text file is one paragraph. Gives
    # each chapter line in it a paragraph of its own. Up to three lines can be a title that takes up several.
    def separate_lines(node)
      return [ node ] unless node.name == "p" && node.at_css("> br")

      lines = node.children.slice_when { |before, _| before.name == "br" }.to_a
      starts = lines.map { |line| starts_chapter?(line) }
      return [ node ] if starts.none? || (lines.size <= 3 && starts.one?)

      lines.zip(starts).slice_when { |before, after| before.last || after.last }.map do |group|
        paragraph = Nokogiri::XML::Node.new("p", node.document)
        group.flat_map(&:first).each { |child| paragraph.add_child(child.dup) }
        paragraph.last_element_child.unlink if paragraph.children.last.name == "br"
        paragraph
      end
    end

    def starts_chapter?(line)
      text = line.map(&:text).join.squish
      text.size <= LONGEST_LINE && text.match?(/\A[[:upper:]]/) && text.match?(CHAPTER_LINE)
    end

    # A typed contents page looks like a run of chapters with next to nothing in them, after which the
    # numbering starts again. Only its last line can have more under it: whatever's in front of chapter one.
    def take_typed_contents(front, chapters)
      names = chapters.map { |chapter| chapter.title[CHAPTER_NAME].to_s.downcase }
      longest = chapters.take_while { |chapter| chapter.word_count <= MOST_WORDS_IN_CONTENTS }.size + 1
      count = (2..longest).select { |index| names[index] == names.first }.max
      return false unless count

      front.concat(chapters.shift(count).flat_map(&:after))
      front.reject! { |node| contents_title?(node) }
      true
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
      node.css("a[href^='#']").reject { |link| footnote_link?(link) }
    end

    def footnote_link?(link)
      link["href"].to_s.match?(ManuscriptHtml::Scrubber::FOOTNOTE_LINK)
    end

    # Pandoc puts every footnote in one list at the end of the document. Takes them out, by ID.
    def take_footnotes(document)
      items = document.css("section > ol > li[id^='fn']")
      items.map { |item| item.parent.parent }.uniq.each(&:unlink)
      items.to_h { |item| [ item["id"], item ] }
    end

    # Keeps the numbers the footnotes had in the whole manuscript.
    def footnotes_for(nodes)
      return "" if @footnotes.empty?

      links = nodes.flat_map { |node| node.css("a[id^='fnref']").to_a }
      footnotes = links.filter_map { |link| @footnotes[link["href"].to_s.delete_prefix("#")] }.uniq
      return "" if footnotes.empty?

      %(<section><hr><ol start="#{footnotes.first["id"].delete_prefix("fn").to_i}">#{footnotes.map(&:to_html).join}</ol></section>)
    end

    # A title is plain text, so a footnote on a heading has its number moved to the start of the chapter.
    def footnote_marks(heading)
      marks = heading ? heading.css("a[id^='fnref']") : []
      return [] if marks.empty?

      paragraph = Nokogiri::XML::Node.new("p", heading.document)
      marks.each { |mark| paragraph.add_child(mark.dup) }
      [ paragraph ]
    end

    def text_without_marks(heading)
      return text_of(heading) unless heading.at_css("a[id^='fnref']")

      heading.dup.tap { |copy| copy.css("a[id^='fnref']").each(&:unlink) }.text.squish
    end
end
