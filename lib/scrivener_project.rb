# Reads a zipped Scrivener 3 project. Only its outline (the .scrivx file) and the text of the scenes in its Draft
# folder are read, and nothing is written to disk.
class ScrivenerProject
  class Error < StandardError
    attr_reader :reason

    def initialize(reason)
      @reason = reason
      super("Couldn't read the Scrivener project: #{reason}")
    end
  end

  Folder = Data.define(:id, :title)

  # How much is unpacked at most, so a small zip can't fill up the server's memory.
  SIZE_LIMIT = 50.megabytes

  # Scrivener on a Mac ends a paragraph with a backslash and a new line, which Pandoc reads as a line break.
  # An even number of backslashes before it is text.
  PARAGRAPH_END = /(?<!\\)((?:\\\\)*)\\\r?\n/n

  def initialize(zipped)
    @unread = SIZE_LIMIT
    @zip = Zip::File.open_buffer(StringIO.new(zipped))
    # Finder adds a __MACOSX folder to the zips it makes, with a hidden copy of some of the files.
    outline = @zip.entries.find { |entry| entry.name.end_with?(".scrivx") && !entry.name.start_with?("__MACOSX/") }
    raise Error.new("unreadable") unless outline

    @path = outline.name.delete_suffix(File.basename(outline.name))
    # Found by its type, because the writer can rename it. Items only have a UUID since Scrivener 3.
    @draft_folder = Nokogiri::XML(read(outline), &:strict).at_xpath("//BinderItem[@Type='DraftFolder'][@UUID]")
    raise Error.new("unreadable") unless @draft_folder
  rescue Zip::Error, Zlib::Error, Nokogiri::XML::SyntaxError
    raise Error.new("unreadable")
  end

  # The folders that could each be a draft, because they have chapters in them. Empty if there's nothing to
  # choose between.
  def folders
    items = draft_items
    items.many? ? items.map { |item| Folder.new(id: item["UUID"], title: title_of(item)) } : []
  end

  # A list of chapters for each of these folders, or one list for the whole Draft folder if there are none.
  def drafts(folder_ids)
    return [ chapters_in(@draft_folder) ] if folder_ids.empty?

    draft_items.select { |item| item["UUID"].in?(folder_ids) }.map { |item| chapters_in(item) }
  end

  private
    def children_of(item) = item.xpath("./Children/BinderItem")
    def title_of(item) = item.at_xpath("./Title")&.text.to_s.squish
    def draft_items = children_of(@draft_folder).select { |item| holds_chapters?(item) }

    # A folder of scenes is a chapter, so a folder with folders like that in it holds chapters.
    def holds_chapters?(item)
      children_of(item).any? { |child| children_of(child).any? }
    end

    def chapters_in(folder)
      children_of(folder).flat_map do |item|
        holds_chapters?(item) ? chapters_in(item) : { title: chapter_title(item), body_html: text_of(item) }
      end
    end

    # A chapter that's only called "Chapter" counts as having no title, so it's shown with its number.
    def chapter_title(item)
      title = title_of(item)
      title unless title.blank? || title.casecmp?("chapter")
    end

    # A chapter's own text, if it has any, and then its scenes. Empty ones are left out.
    def text_of(item)
      [ item, *children_of(item) ].filter_map { |scene| html_of(scene) }.join("<hr>")
    end

    def html_of(scene)
      file = @zip.find_entry("#{@path}Files/Data/#{scene["UUID"]}/content.rtf")
      return unless file

      html = Pandoc.to_html(read(file).gsub(PARAGRAPH_END, "\\1\\par\n"), from: "rtf")
      html if Nokogiri::HTML5.fragment(html).text.present?
    rescue Zip::Error, Zlib::Error
      raise Error.new("unreadable")
    end

    # Counts what's really unpacked, because the sizes a zip gives for its files can be wrong.
    def read(file)
      content = file.get_input_stream { |stream| stream.read(@unread + 1) }.to_s
      @unread -= content.bytesize
      raise Error.new("too_big") if @unread.negative?

      content.b
    end
end
