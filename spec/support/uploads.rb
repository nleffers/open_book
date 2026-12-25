require "zip"

# Pandoc can't read the newer kind of zip file, which rubyzip makes by default.
Zip.write_zip64_support = false

# Creates uploads the way a writer's file would, and clears the files they leave in tmp/storage.
module UploadHelpers
  def create_upload(text = "The lamp went out.", file: word_file(text), filename: "The Lighthouse FINAL.docx", project: projects(:novel), destination: "new")
    project.uploads.create!(destination:, file: { io: StringIO.new(file), filename: })
  end

  # A zipped Scrivener 3 project. Its Draft folder holds these items: a folder is a title and a list of items, and
  # a scene is a title and its RTF text, or nil if it has none. An item's ID is "ID-" and its title. Snapshots are
  # by the scene's title: each is a name, a date and its RTF text.
  def scrivener_file(*items, path: "The Lighthouse.scriv/", outline: nil, snapshots: {}, extra: {})
    scenes = {}
    outline ||= <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <ScrivenerProject Version="2.0"><Binder>
        <BinderItem UUID="DRAFT" Type="DraftFolder"><Title>My book</Title>#{scrivener_items(items, scenes)}</BinderItem>
        <BinderItem UUID="RESEARCH" Type="ResearchFolder"><Title>Research</Title></BinderItem>
      </Binder></ScrivenerProject>
    XML
    files = scenes.to_h { |id, text| [ "#{path}Files/Data/#{id}/content.rtf", "{\\rtf1\\ansi #{text}}" ] }
    snapshots.each { |title, list| files.merge!(scrivener_snapshots("#{path}Snapshots/ID-#{title}.snapshots/", list)) }

    Zip::OutputStream.write_buffer { |zip|
      { **extra, "#{path}The Lighthouse.scrivx" => outline, **files }.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    }.string
  end

  def create_scrivener_upload(*items, snapshots: {}, **options)
    create_upload(file: scrivener_file(*items, snapshots:), filename: "The Lighthouse.scriv.zip", **options)
  end

  # The smallest Word file Pandoc can read. A blank line starts a new paragraph.
  def word_file(text)
    paragraphs = text.split("\n\n").map do |paragraph|
      "<w:p><w:r>#{paragraph.split("\n").map { |line| "<w:t>#{ERB::Util.html_escape(line)}</w:t>" }.join("<w:br/>")}</w:r></w:p>"
    end

    Zip::OutputStream.write_buffer { |zip|
      {
        "[Content_Types].xml" => '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
        "_rels/.rels" => '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>',
        "word/document.xml" => %(<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>#{paragraphs.join}</w:body></w:document>)
      }.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    }.string
  end

  private
    # As Scrivener 3.5.2 writes them: a list, and a file for each one, named after its date.
    def scrivener_snapshots(path, list)
      index = list.map { |name, date, _| "<Snapshot><Title>#{name}</Title><Date>#{date}</Date></Snapshot>" }.join
      files = list.to_h { |_, date, text| [ "#{path}#{date.sub(/ (?=[+-]\d+\z)/, "").tr(" :", "-")}.rtf", "{\\rtf1\\ansi #{text}}" ] }
      { "#{path}index.xml" => %(<?xml version="1.0" encoding="UTF-8"?><Snapshots Version="1.0">#{index}</Snapshots>), **files }
    end

    def scrivener_items(items, scenes)
      items.map { |title, content|
        scenes["ID-#{title}"] = content if content.is_a?(String)
        inside = scrivener_items(content, scenes) if content.is_a?(Array)
        %(<BinderItem UUID="ID-#{title}" Type="#{inside ? "Folder" : "Text"}"><Title>#{title}</Title>#{inside}</BinderItem>)
      }.join.then { |xml| "<Children>#{xml}</Children>" }
    end
end

RSpec.configure do |config|
  config.include UploadHelpers

  config.after(:suite) do
    FileUtils.rm_rf(Dir.glob("#{ActiveStorage::Blob.service.root}/*"))
  end
end
