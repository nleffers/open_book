require "rails_helper"

RSpec.describe Upload do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects

  let(:storage) { ActiveStorage::Blob.service }

  # The HTML as it's stored, without decrypting it.
  def stored_html(upload)
    described_class.connection.select_value("SELECT html FROM uploads WHERE id = #{upload.id}")
  end

  it "waits, with its conversion queued" do
    upload = nil
    expect { upload = create_upload }.to have_enqueued_job(ConvertUploadJob)
    expect(upload).to be_waiting
    expect(storage.exist?(upload.file.key)).to be(true)
  end

  it "needs a file, and a type it can convert" do
    upload = projects(:novel).uploads.new(file_type: "pdf")
    expect(upload).not_to be_valid
    expect(upload.errors.attribute_names).to contain_exactly(:file, :file_type)
  end

  it "works out the type from the file's name" do
    types = %w[ book.docx Book.DOCX book.md book.markdown book.txt book.pdf book ].map do |filename|
      projects(:novel).uploads.new(file: { io: StringIO.new("x"), filename: }).tap(&:valid?).file_type
    end
    expect(types).to eq([ "docx", "docx", "markdown", "markdown", "text", nil, nil ])
  end

  it "limits the size, with more room for Word files" do
    stub_const("#{described_class}::SIZE_LIMITS", { "docx" => 2.megabytes, "markdown" => 1.megabyte, "text" => 1.megabyte })
    content = "x" * (1.megabyte + 1)
    expect { create_upload(content, file_type: "docx") }.not_to raise_error
    expect { create_upload(content) }.to raise_error(ActiveRecord::RecordInvalid, /File is too big. The limit for this type is 1 MB/)
    expect { create_upload("x" * 1.megabyte) }.not_to raise_error
  end

  it "refuses a file with too many tags before reading its HTML" do
    stub_const("#{described_class}::MOST_TAGS", 10)
    upload = create_upload("x\n" * 10)
    expect(ManuscriptHtml).not_to receive(:sanitize)
    upload.convert
    expect(upload.reload).to have_attributes(status: "failed", failure: "too_big")
  end

  it "refuses a file that isn't really text" do
    %w[ text markdown ].each do |file_type|
      upload = create_upload("PNG\0\x01\xFF".b, file_type:)
      upload.convert
      expect(upload.reload).to have_attributes(status: "failed", failure: "unreadable")
    end
  end

  it "doesn't keep the file's name" do
    expect(create_upload.reload.file.filename.to_s).to eq("manuscript")
  end

  it "converts each type of file" do
    word = create_upload(file_fixture("manuscript.docx").binread, file_type: "docx")
    markdown = create_upload("She *never* climbed.", file_type: "markdown")
    text = create_upload("She *never* climbed.", file_type: "text")
    [ word, markdown, text ].each(&:convert)

    expect([ word, markdown, text ]).to all(be_converted)
    expect(word.reload.html).to include("<em>never</em>")
    expect(markdown.reload.html).to eq("<p>She <em>never</em> climbed.</p>\n")
    expect(text.reload.html).to eq("<p>She *never* climbed.</p>")
  end

  it "cleans the HTML, keeping links within the document" do
    upload = create_upload("[One](#one) [evil](javascript:alert(1))<script>alert(1)</script>", file_type: "markdown")
    upload.convert
    expect(upload.reload.html).to eq("<p><a href=\"#one\">One</a> evil</p>\n")
  end

  it "encrypts the HTML" do
    upload = create_upload("The lamp went out.")
    upload.convert
    expect(stored_html(upload)).to be_present
    expect(stored_html(upload)).not_to include("lamp")
  end

  it "deletes the file once it's converted" do
    upload = create_upload
    key = upload.file.key
    upload.convert
    expect(storage.exist?(key)).to be(false)
    expect(ActiveStorage::Blob.where(key:)).to be_empty
  end

  it "deletes the file when it can't be converted, and says why" do
    upload = create_upload("not a Word file", file_type: "docx")
    key = upload.file.key
    upload.convert
    expect(upload.reload).to be_failed
    expect(upload.failure_message).to start_with("We couldn't read that file.")
    expect(storage.exist?(key)).to be(false)
  end

  it "goes when its project is deleted, along with its file" do
    upload = create_upload(project: projects(:sequel))
    key = upload.file.key
    perform_enqueued_jobs(only: ActiveStorage::PurgeJob) { projects(:sequel).destroy! }
    expect(described_class.where(id: upload.id)).to be_empty
    expect(storage.exist?(key)).to be(false)
  end

  describe ".clear_abandoned" do
    it "deletes uploads nobody reviewed, and failed ones, after a week" do
      unreviewed, failed = create_upload, create_upload
      unreviewed.convert
      failed.fail_with("unreadable")

      travel(6.days) { described_class.clear_abandoned }
      expect(described_class.count).to eq(2)
      travel(8.days) { described_class.clear_abandoned }
      expect(described_class.count).to eq(0)
    end
  end

  describe ".clear_left_behind" do
    it "fails an upload that was cut off, and deletes its file" do
      upload = create_upload
      upload.converting!
      key = upload.file.key
      travel(31.minutes) { described_class.clear_left_behind }
      expect(upload.reload).to be_failed
      expect(storage.exist?(key)).to be(false)
    end

    it "deletes a file left by a conversion that worked, and keeps its HTML" do
      upload = create_upload
      upload.update!(status: :converted, html: "<p>Done</p>")
      travel(31.minutes) { described_class.clear_left_behind }
      expect(upload.reload).to have_attributes(status: "converted", html: "<p>Done</p>")
      expect(upload.file).not_to be_attached
    end

    it "leaves a recent one alone" do
      upload = create_upload
      travel(29.minutes) { described_class.clear_left_behind }
      expect(upload.reload).to be_waiting
      expect(upload.file).to be_attached
    end
  end
end
