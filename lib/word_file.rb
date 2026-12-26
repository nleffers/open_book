# Reads a Word file (.docx) as HTML. Pandoc does the reading, but drops each paragraph's alignment and indent, so this marks
# them first (ParagraphLayout). They can come from the paragraph itself or from its style.
class WordFile
  NAMESPACE = { "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main" }
  TEXT = "word/document.xml"
  STYLES = "word/styles.xml"

  # Reading the text here takes about 12 times its size in memory, next to what Pandoc needs. A novel's is about 4 MB. A file
  # with more than this is converted without its layout.
  SIZE_LIMIT = 10.megabytes

  Layout = Data.define(:alignment, :left, :first_line) do
    # What a paragraph or style doesn't say comes from the style it's based on.
    def or(other) = other ? with(**other.to_h.merge(to_h.compact)) : self
    def mark = ParagraphLayout.mark(alignment, left: left.to_i, first_line: first_line.to_i)
  end

  def initialize(docx)
    @docx = docx
  end

  def to_html
    ParagraphLayout.apply(Pandoc.to_html(marked, from: "docx"))
  end

  private
    # The same file, with marks in its text. Everything else in it is copied as it is, without unpacking it. If this can't read
    # the file, Pandoc gets it as it came, and says whether it's damaged.
    def marked
      zip = Zip::File.open_buffer(StringIO.new(@docx))
      document = parse(zip, TEXT) or return @docx

      mark_paragraphs(document, layouts_in(parse(zip, STYLES)))
      Zip::OutputStream.write_buffer { |copy|
        zip.each do |entry|
          next copy.copy_raw_entry(entry) unless entry.name == TEXT

          copy.put_next_entry(TEXT)
          copy.write(document.to_xml(save_with: Nokogiri::XML::Node::SaveOptions::AS_XML))
        end
      }.string
    rescue Zip::Error, Zlib::Error, Nokogiri::XML::SyntaxError
      @docx
    end

    def parse(zip, name)
      entry = zip.find_entry(name) or return
      xml = entry.get_input_stream { |stream| stream.read(SIZE_LIMIT + 1) }.to_s
      Nokogiri::XML(xml, &:strict) if xml.bytesize <= SIZE_LIMIT
    end

    def mark_paragraphs(document, styles)
      document.xpath("//w:p", NAMESPACE).each do |paragraph|
        properties = paragraph.at_xpath("w:pPr", NAMESPACE)
        style = styles[properties&.at_xpath("w:pStyle/@w:val", NAMESPACE)&.value] || styles[nil]
        mark = layout_of(properties).or(style).mark
        text = paragraph.at_xpath(".//w:t", NAMESPACE) if mark && !properties&.at_xpath("w:numPr", NAMESPACE)
        next unless text

        text.content = [ mark ].pack("U") + text.content
        # Pandoc makes an indented paragraph a quote.
        properties.at_xpath("w:ind", NAMESPACE)&.unlink
      end
    end

    # Each style's layout, by its ID. The default's is under nil, for paragraphs that don't name one.
    def layouts_in(document)
      return {} unless document

      styles = document.xpath("//w:style[@w:type='paragraph']", NAMESPACE).index_by { |style| style["w:styleId"] }
      layouts = styles.transform_values { |style| layout_with_parents(style, styles) }
      default = styles.find { |_, style| style["w:default"].in?(%w[ 1 true ]) }
      default ? layouts.merge(nil => layouts[default.first]) : layouts
    end

    # A damaged file could have styles based on each other in a circle, so each is only used once.
    def layout_with_parents(style, styles, seen = [])
      layout = layout_of(style.at_xpath("w:pPr", NAMESPACE))
      parent = styles[style.at_xpath("w:basedOn/@w:val", NAMESPACE)&.value]
      parent && !parent.in?(seen) ? layout.or(layout_with_parents(parent, styles, [ *seen, style ])) : layout
    end

    def layout_of(properties)
      alignment = properties&.at_xpath("w:jc/@w:val", NAMESPACE)&.value
      indent = properties&.at_xpath("w:ind", NAMESPACE)
      hanging = indent&.[]("w:hanging")

      Layout.new(
        alignment: alignment == "end" ? "right" : alignment,
        left: (indent["w:left"] || indent["w:start"] if indent),
        first_line: (hanging ? -hanging.to_i : indent["w:firstLine"] if indent)
      )
    end
end
