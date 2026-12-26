# Reads a zipped Scrivener 3 project. Only its outline (the .scrivx file) and the scenes in its Draft folder, with
# their footnotes and snapshots, and the export settings are read, and nothing is written to disk.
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

  def initialize(zipped)
    @unread = SIZE_LIMIT
    @zip = Zip::File.open_buffer(StringIO.new(zipped))
    # Finder adds a __MACOSX folder to the zips it makes, with a hidden copy of some of the files.
    outline = @zip.entries.find { |entry| entry.name.end_with?(".scrivx") && !entry.name.start_with?("__MACOSX/") }
    raise Error.new("unreadable") unless outline

    @path = outline.name.delete_suffix(File.basename(outline.name))
    # Found by its type, because the writer can rename it. Items only have a UUID since Scrivener 3.
    @outline = Nokogiri::XML(read(outline), &:strict)
    @draft_folder = @outline.at_xpath("//BinderItem[@Type='DraftFolder'][@UUID]")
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
    return [ draft_from(@draft_folder) ] unless version_ids

    folder_items.flat_map do |item|
      versions_of(item).select { |version| version.id.in?(version_ids) }.map { |version| draft_from(item, version.snapshot) }
    end
  end

  # What its chapters are called, such as "scene" (Draft::UNITS).
  def unit
    @unit ||= sections.unit(chapter_items(@draft_folder))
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
    def draft_from(folder, snapshot = nil)
      text = ScrivenerText.new
      chapter_items(folder).map do |item|
        body_html = text_of(item, snapshot, text)
        { title: chapter_title(item), body_html: snapshot ? body_html.presence : body_html }
      end
    end

    def chapter_items(folder)
      children_of(folder).flat_map { |item| holds_chapters?(item) ? chapter_items(item) : [ item ] }
    end

    def scenes_in(folder)
      chapter_items(folder).flat_map { |item| [ item, *children_of(item) ] }
    end

    # A chapter that's only called "Chapter", or "Scene" if that's what they are, counts as having no title, so it's shown
    # with its number.
    def chapter_title(item)
      title = title_of(item)
      title unless title.blank? || title.downcase.in?([ "chapter", unit ])
    end

    # A chapter's own text, if it has any, and then its scenes, with their titles if exporting them would show those. Empty
    # ones are left out.
    def text_of(item, snapshot, text)
      own_text = html_of(item, snapshot, text)
      scenes = children_of(item).filter_map do |scene|
        html = html_of(scene, snapshot, text) or next
        sections.title_shown?(scene) && title_of(scene).present? ? "<h2>#{ERB::Util.html_escape(title_of(scene))}</h2>#{html}" : html
      end
      join_scenes([ *own_text, *scenes ])
    end

    # The export settings are only extras, so if they're damaged, the project is imported as if it had none.
    def sections
      @sections ||= begin
        formats = @zip.entries.select { |entry| entry.name.start_with?("#{@path}Settings/Compile Formats/") && entry.name.end_with?(".scrformat") }
        ScrivenerSections.new(@outline, xml_in("Settings/compile.xml"),
          formats.to_h { |entry| [ File.basename(entry.name, ".scrformat"), -> { xml_in(entry.name.delete_prefix(@path)) } ] })
      end
    end

    def xml_in(name)
      file = @zip.find_entry("#{@path}#{name}")
      Nokogiri::XML(read(file), &:strict) if file
    rescue Nokogiri::XML::SyntaxError
      nil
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

      # A title is enough of a break by itself.
      scenes.reduce("") { |text, scene| text + (text.empty? || scene.start_with?("<h2>") ? "" : "<hr>") + scene } + ("<section><hr><ol>#{footnotes.join}</ol></section>" if footnotes.any?).to_s
    end

    def add_to_footnote_numbers(scene, count)
      add = ->(text) { text.sub(/\d+\z/) { |number| number.to_i + count } }

      scene.css("a.footnote-ref sup").each { |number| number.content = add.(number.text) }
      scene.css("a.footnote-ref, a.footnote-back, section.footnotes > ol > li").each do |node|
        node["id"] = add.(node["id"]) if node["id"]
        node["href"] = add.(node["href"]) if node["href"]
      end
    end

    def html_of(scene, snapshot, text)
      file = snapshot ? snapshot_file(scene, snapshot) : @zip.find_entry("#{@path}Files/Data/#{scene["UUID"]}/content.rtf")
      return unless file

      html = ParagraphLayout.apply(Pandoc.to_html(text.for_pandoc(read(file), sidebar_footnotes(scene)), from: "rtf"))
      html if Nokogiri::HTML5.fragment(html).text.present?
    end

    # The RTF of each, by its ID. Comments are in the same file, and are left out because they're private.
    def sidebar_footnotes(scene)
      notes = xml_in("Files/Data/#{scene["UUID"]}/content.comments")
      notes ? notes.xpath("//Comment[@Footnote='Yes']").to_h { |note| [ note["ID"], note.text ] } : {}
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
