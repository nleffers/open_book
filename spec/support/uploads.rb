require "zip"

# Pandoc can't read the newer kind of zip file, which rubyzip makes by default.
Zip.write_zip64_support = false

# Creates uploads the way a writer's file would, and clears the files they leave in tmp/storage.
module UploadHelpers
  def create_upload(text = "The lamp went out.", file: word_file(text), project: projects(:novel), destination: "new")
    project.uploads.create!(destination:, file: { io: StringIO.new(file), filename: "The Lighthouse FINAL.docx" })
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
end

RSpec.configure do |config|
  config.include UploadHelpers

  config.after(:suite) do
    FileUtils.rm_rf(Dir.glob("#{ActiveStorage::Blob.service.root}/*"))
  end
end
