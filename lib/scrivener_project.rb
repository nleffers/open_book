# Reads a zipped Scrivener 3 project. Only its outline (the .scrivx file) and the scenes in its Draft folder, with
# their snapshots, are read, and nothing is written to disk.
class ScrivenerProject
  class Error < StandardError
    attr_reader :reason

    def initialize(reason)
      @reason = reason
      super("Couldn't read the Scrivener project: #{reason}")
    end
  end

  # A folder that could be a draft, and the versions of it: its snapshots, by name, and its current text. A version's
  # ID says which one it is without its name, because the job that imports it is stored unencrypted.
  Folder = Data.define(:title, :everything, :versions)
  Version = Data.define(:id, :snapshot, :scenes)

  # How much is unpacked at most, so a small zip can't fill up the server's memory.
  SIZE_LIMIT = 50.megabytes

  # Scrivener on a Mac ends a paragraph with a backslash and a new line, which Pandoc reads as a line break.
  # An even number of backslashes before it is text.
  PARAGRAPH_END = /(?<!\\)((?:\\\\)*)\\\r?\n/n

  # What Scrivener types into a scene's text around the writer's private notes, their footnotes, and text whose
  # formatting is kept on export. To Pandoc, they're only more text.
  ANNOTATION = /\\\{\\\\Scrv_annot .*?\\\\text=(.*?)\\\\end_Scrv_annot\\\}/mn
  FOOTNOTE = /\\\{\\\\Scrv_fn=(.*?)\\\\end_Scrv_fn\\\}/mn
  PRESERVED = /\\\{\\\\Scrv_ps=(.*?)\\\\end_Scrv_ps\\\}/mn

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

  # The whole Draft folder, and then each folder in it with chapters, if there's more than one.
  def folders
    folder_items.map { |item| Folder.new(title: title_of(item), everything: item == @draft_folder, versions: versions_of(item)) }
  end

  # Whether there's more than one version for the writer to choose from.
  def choice?
    folders.flat_map(&:versions).many?
  end

  # A list of chapters for each of these versions, in the order they're listed. If nobody had to choose, it's the
  # current text of the whole Draft folder.
  def drafts(version_ids = nil)
    return [ chapters_in(@draft_folder) ] unless version_ids

    folder_items.flat_map do |item|
      versions_of(item).select { |version| version.id.in?(version_ids) }.map { |version| chapters_in(item, version.snapshot) }
    end
  end

  private
    def children_of(item) = item.xpath("./Children/BinderItem")
    def title_of(item) = item.at_xpath("./Title")&.text.to_s.squish

    def folder_items
      items = children_of(@draft_folder).select { |item| holds_chapters?(item) }
      [ @draft_folder, *(items if items.many?) ]
    end

    # A folder of scenes is a chapter, so a folder with folders like that in it holds chapters.
    def holds_chapters?(item)
      children_of(item).any? { |child| children_of(child).any? }
    end

    # The current text comes last, because it's the newest, and the snapshots are in the order they were taken.
    def versions_of(folder)
      snapshots = scenes_in(folder).flat_map { |scene| snapshots_of(scene).uniq(&:first) }.group_by(&:first)
      named = snapshots.sort_by { |_, taken| taken.map(&:last).min }.map.with_index do |(name, taken), index|
        Version.new(id: "#{folder["UUID"]}:#{index}", snapshot: name, scenes: taken.size)
      end
      [ *named, Version.new(id: "#{folder["UUID"]}:current", snapshot: nil, scenes: nil) ]
    end

    # From the current text, or the snapshots with this name. A chapter without any wasn't in that draft, so it has no
    # text at all. It's still in the list, so the chapters after it keep their numbers.
    def chapters_in(folder, snapshot = nil)
      children_of(folder).flat_map do |item|
        next chapters_in(item, snapshot) if holds_chapters?(item)

        body_html = text_of(item, snapshot)
        { title: chapter_title(item), body_html: snapshot ? body_html.presence : body_html }
      end
    end

    def scenes_in(folder)
      children_of(folder).flat_map { |item| holds_chapters?(item) ? scenes_in(item) : [ item, *children_of(item) ] }
    end

    # A chapter that's only called "Chapter" counts as having no title, so it's shown with its number.
    def chapter_title(item)
      title = title_of(item)
      title unless title.blank? || title.casecmp?("chapter")
    end

    # A chapter's own text, if it has any, and then its scenes. Empty ones are left out.
    def text_of(item, snapshot)
      join_scenes([ item, *children_of(item) ].filter_map { |scene| html_of(scene, snapshot) })
    end

    # Pandoc numbers each scene's footnotes from 1, and lists them under it. A chapter's are numbered all the way
    # through, and listed at the end.
    def join_scenes(scenes)
      footnotes = []
      scenes = scenes.map do |html|
        scene = Nokogiri::HTML5.fragment(html)
        next html unless list = scene.at_css("section.footnotes")

        add_to_footnote_numbers(scene, footnotes.size)
        footnotes.concat(list.css("> ol > li").map(&:to_html))
        list.unlink
        scene.to_html
      end

      scenes.join("<hr>") + ("<section><hr><ol>#{footnotes.join}</ol></section>" if footnotes.any?).to_s
    end

    def add_to_footnote_numbers(scene, count)
      add = ->(text) { text.sub(/\d+\z/) { |number| number.to_i + count } }

      scene.css("a.footnote-ref sup").each { |number| number.content = add.(number.text) }
      scene.css("a.footnote-ref, a.footnote-back, section.footnotes > ol > li").each do |node|
        node["id"] = add.(node["id"]) if node["id"]
        node["href"] = add.(node["href"]) if node["href"]
      end
    end

    def html_of(scene, snapshot)
      file = snapshot ? snapshot_file(scene, snapshot) : @zip.find_entry("#{@path}Files/Data/#{scene["UUID"]}/content.rtf")
      return unless file

      html = Pandoc.to_html(for_pandoc(read(file)), from: "rtf")
      html if Nokogiri::HTML5.fragment(html).text.present?
    end

    # Pandoc leaves out annotations, and \footnote is a real footnote. Each stays a group, so formatting that changes inside
    # one doesn't carry on after it.
    def for_pandoc(rtf)
      rtf.gsub(PARAGRAPH_END, "\\1\\par\n")
        .gsub(ANNOTATION) { "{\\*\\annotation #{$1}}" }
        .gsub(FOOTNOTE) { "{\\footnote #{$1}}" }
        .gsub(PRESERVED) { $1 }
    end

    # The name and date of each of a scene's snapshots, newest first. The text is in a file named after the date.
    def snapshots_of(scene)
      @snapshots ||= {}
      @snapshots[scene["UUID"]] ||= begin
        index = @zip.find_entry("#{snapshots_path(scene)}index.xml")
        list = index ? Nokogiri::XML(read(index)).xpath("//Snapshot") : []
        list.map { |snapshot| [ title_of(snapshot).presence || "Untitled", snapshot.at_xpath("./Date")&.text.to_s ] }.sort_by(&:last).reverse
      end
    end

    # The newest one with this name. "2024-04-08 04:13:57 -0600" is in 2024-04-08-04-13-57-0600.rtf.
    def snapshot_file(scene, name)
      _, date = snapshots_of(scene).find { |title, _| title == name }
      return unless date

      @zip.entries.find do |entry|
        entry.name.start_with?(snapshots_path(scene)) && entry.name.end_with?(".rtf") && File.basename(entry.name).scan(/\d+/) == date.scan(/\d+/)
      end
    end

    def snapshots_path(scene) = "#{@path}Snapshots/#{scene["UUID"]}.snapshots/"

    # Counts what's really unpacked, because the sizes a zip gives for its files can be wrong.
    def read(file)
      content = file.get_input_stream { |stream| stream.read(@unread + 1) }.to_s
      @unread -= content.bytesize
      raise Error.new("too_big") if @unread.negative?

      content.b
    rescue Zip::Error, Zlib::Error
      raise Error.new("unreadable")
    end
end
