# Gets a scene's RTF ready for Pandoc, which doesn't know what's Scrivener's own. One of these does a whole draft, in order,
# because its automatic numbers count up through it.
class ScrivenerText
  # Scrivener on a Mac ends a paragraph with a backslash and a new line, which Pandoc reads as a line break.
  # An even number of backslashes before it is text.
  PARAGRAPH_END = /(?<!\\)((?:\\\\)*)\\\r?\n/n

  # What Scrivener types into a scene's text around the writer's private notes, their footnotes, and text whose
  # formatting is kept on export. To Pandoc, they're only more text.
  ANNOTATION = /\\\{\\\\Scrv_annot .*?\\\\text=(.*?)\\\\end_Scrv_annot\\\}/mn
  FOOTNOTE = /\\\{\\\\Scrv_fn=(.*?)\\\\end_Scrv_fn\\\}/mn
  PRESERVED = /\\\{\\\\Scrv_ps=(.*?)\\\\end_Scrv_ps\\\}/mn

  # Text with a comment or footnote in the sidebar is a link to it. A link has no other link inside, and stopping at one keeps
  # this fast on a damaged file.
  SIDEBAR_LINK = /\{\\field\{\\\*\\fldinst\s?\{HYPERLINK "scrivcmt:\/\/(?<id>[\h-]+)"\}\}(?<group>\{(?!\\field)(?>[^{}\\]+|\\.|\g<group>)*\})\}/mn

  # Scrivener fills these in when it exports, such as <$n> for a number or <$fullname>.
  PLACEHOLDER = /<!?\$(?:--)?([a-z]+)[^<>{}\\]*>/in

  # \pard starts a new layout, and the codes after it say what it is. It lasts until the next one. A space after a code is
  # part of it.
  LAYOUT = /\\pard(?![a-z]) ?(?:\s*\\(?!(?:pard?|cell|row)(?![a-z]))[a-z]+-?\d* ?)*/n
  NEXT_PARAGRAPH = /\\par(?![a-z]) ?(?!\s*(?:\\pard(?![a-z])|\}))/n

  def initialize
    @number = @subnumber = 0
  end

  # Sidebar footnotes are the RTF of each, by its ID.
  def for_pandoc(rtf, sidebar_footnotes = {})
    rtf = rtf.gsub(PARAGRAPH_END, "\\1\\par\n")
    rtf = rtf.gsub(SIDEBAR_LINK) { |link| "#{link}#{footnote(sidebar_footnotes[$~[:id]])}" }
    without_scrivener_codes(mark_layout(rtf)).gsub(PLACEHOLDER) { fill_in($1.downcase) }
  end

  private
    # Only the text of the note, because one RTF document can't go inside another, and its layout isn't the scene's.
    def footnote(rtf)
      return unless rtf

      text = rtf.b.gsub(PARAGRAPH_END, "\\1\\par\n")[/\\pard(?![a-z]).*(?=\})/mn]
      "{\\footnote #{text.gsub(/\\pard(?![a-z])/n, "")}}" if text
    end

    # Pandoc leaves out annotations, and \footnote is a real footnote. Each stays a group, so formatting that changes
    # inside one doesn't carry on after it.
    def without_scrivener_codes(rtf)
      rtf.gsub(ANNOTATION) { "{\\*\\annotation #{$1}}" }
        .gsub(FOOTNOTE) { "{\\footnote #{$1}}" }
        .gsub(PRESERVED) { $1 }
    end

    def mark_layout(rtf)
      mark = nil
      rtf.gsub(Regexp.union(LAYOUT, NEXT_PARAGRAPH)) do |code|
        mark = mark_for(code) if code.start_with?("\\pard")
        # As RTF writes characters that aren't in the oldest character set.
        mark ? "#{code}{\\uc0\\u#{mark} }" : code
      end
    end

    def mark_for(layout)
      alignment = { "\\qc" => "center", "\\qr" => "right" }[layout[/\\q[cr](?![a-z])/n]]
      ParagraphLayout.mark(alignment, left: layout[/\\li(-?\d+)/n, 1].to_i, first_line: layout[/\\fi(-?\d+)/n, 1].to_i)
    end

    # Numbers count up, and subnumbers start again at each number. The rest are left out, so readers don't see code.
    def fill_in(name)
      case name
      when "n"
        @subnumber = 0
        (@number += 1).to_s
      when "sn"
        (@subnumber += 1).to_s
      else
        ""
      end
    end
end
