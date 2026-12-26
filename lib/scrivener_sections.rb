# What a Scrivener project says about the kinds of document in it. Every document has a type, such as "Scene" or "Recipe",
# from the writer or from its place in the outline. The project's export settings give each type a layout.
class ScrivenerSections
  # Types that have a name of their own in the app.
  NAMED = %w[ act scene page ]

  # Scrivener's templates each bring an export format, and for these its name is the only sign of what the writing is.
  FORMATS = {
    "poem" => /\APoem\z/,
    "section" => /\A(?:APA Format|MLA Format|Chicago Essay|Undergraduate Essay|Research Proposal|Persuasive Lecture|Recipe Collection)\b/
  }

  # The export formats saved in the project are a hash of name to a block that reads the file.
  def initialize(outline, settings, formats)
    @types = outline.at_xpath("//SectionTypes")
    @settings = settings
    @formats = formats
  end

  # What to call these chapters: what most of them are, if that has a name, or what the export formats say.
  def unit(chapters)
    type = chapters.map { |item| names[type_of(item)].to_s.downcase }.tally.max_by(&:last)&.first
    return type if type.in?(NAMED)

    FORMATS.find { |_, pattern| @formats.each_key.any?(pattern) }&.first || "chapter"
  end

  # Whether exporting the project puts this document's title above its text. Unknown counts as no: a novel's scenes often have
  # titles that are only for the writer.
  def title_shown?(item)
    type_of(item).in?(types_with_titles)
  end

  private
    def names
      @names ||= @types ? @types.xpath("./TypeDefinitions/Type").to_h { |type| [ type["ID"], type.text ] } : {}
    end

    # The types by place are a list for each kind of document, from the top of the outline down. The last is for any deeper.
    def type_of(item)
      chosen = item.at_xpath("./MetaData/SectionType")&.text
      return chosen if chosen

      kind = item["Type"] == "Folder" ? "Folders" : item.at_xpath("./Children/BinderItem") ? "Containers" : "Files"
      by_level = @types ? @types.xpath("./LevelTypes/#{kind}/Type").map(&:text) : []
      by_level[item.ancestors("BinderItem").size] || by_level.last
    end

    def types_with_titles
      @types_with_titles ||= begin
        id = last_format
        layouts = format_layouts(id)
        types = @settings&.xpath("//FormatSettings/Format")&.find { |format| format["ID"] == id }&.xpath("./SectionLayouts/Type").to_a
        types.select { |type| type.text.in?(layouts) }.pluck("ID")
      end
    end

    # The format the writer last exported with, for the kind of file they last exported.
    def last_format
      kind = @settings&.at_xpath("//CurrentFileType")&.text
      @settings&.at_xpath("//LastUsedFormats")&.element_children&.find { |format| format.name == kind }&.text
    end

    # The IDs of a format's layouts that include titles. Scrivener's own formats aren't in the project, so theirs aren't known.
    def format_layouts(id)
      format = @formats.each_value.lazy.filter_map(&:call).find { |file| file.root["ID"] == id } if id
      format ? format.xpath("//SectionLayouts/Layout[Include/@Titles='Yes']").pluck("ID") : []
    end
end
