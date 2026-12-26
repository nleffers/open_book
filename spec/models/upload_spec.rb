require "rails_helper"

RSpec.describe Upload do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters

  let(:storage) { ActiveStorage::Blob.service }

  it "waits, with its conversion queued" do
    upload = nil
    expect { upload = create_upload }.to have_enqueued_job(ConvertUploadJob)
    expect(upload).to be_waiting
    expect(storage.exist?(upload.file.key)).to be(true)
  end

  it "needs a file, and a type it can convert" do
    upload = projects(:novel).uploads.new(file_type: "pdf", destination: "new")
    expect(upload).not_to be_valid
    expect(upload.errors.attribute_names).to contain_exactly(:file, :file_type)
  end

  it "only takes Word files and Scrivener projects" do
    types = %w[ book.docx Book.DOCX book.zip book.scriv.zip book.scriv ].map { |filename| projects(:novel).uploads.new(destination: "new", form: "Poems", file: { io: StringIO.new("x"), filename: }) }
    expect(types).to all(be_valid)

    %w[ book.txt book.md book.pdf book.doc book.scrivx book ].each do |filename|
      upload = projects(:novel).uploads.new(destination: "new", file: { io: StringIO.new("x"), filename: })
      expect(upload.tap(&:valid?).errors.full_messages).to eq([ "File type must be Word (.docx) or a zipped Scrivener project" ]), filename
    end
  end

  it "needs to know what's in a Word file that starts a draft, and doesn't ask about anything else" do
    [ nil, "", "Opera" ].each { |form| expect { create_upload(form:) }.to raise_error(ActiveRecord::RecordInvalid, /Choose what you're uploading/) }
    expect { create_upload(form: nil, destination: "current") }.not_to raise_error
    expect { create_scrivener_upload([ "One", [] ], form: nil) }.not_to raise_error
  end

  it "limits the size" do
    stub_const("#{described_class}::SIZE_LIMIT", 1.megabyte)
    expect { create_upload(file: "x" * (1.megabyte + 1)) }.to raise_error(ActiveRecord::RecordInvalid, /File is too big. The limit is 1 MB/)
    expect { create_upload(file: "x" * 1.megabyte) }.not_to raise_error
  end

  it "doesn't keep the file's name" do
    expect(create_upload.reload.file.filename.to_s).to eq("manuscript")
  end

  describe "turning into chapters" do
    let(:novel) { projects(:novel) }

    it "calls them what the writer said a Word file has" do
      perform_enqueued_jobs { create_upload("ACT ONE\n\nThe lamp goes out.\n\nACT TWO\n\nIt's noon.", form: "Stage or radio play") }
      expect(novel.drafts.last.unit).to eq("act")
      expect(novel.drafts.last.chapters.size).to eq(2)
    end

    it "calls them what the current draft does, if they're added to it" do
      novel.drafts.last.update!(unit: "scene")
      perform_enqueued_jobs { create_upload("Scene 1\n\nOne.\n\nScene 2\n\nTwo.", form: "Poems", destination: "current") }
      expect(novel.drafts.last.unit).to eq("scene")
      expect(novel.drafts.last.chapters.last(2).map(&:body_html)).to eq([ "<p>One.</p>", "<p>Two.</p>" ])
    end

    it "calls them what a Scrivener project does" do
      types = %(<SectionTypes><TypeDefinitions><Type ID="S">Scene</Type></TypeDefinitions><LevelTypes><Files><Type>S</Type></Files></LevelTypes></SectionTypes>)
      perform_enqueued_jobs { create_scrivener_upload([ "Scene", "Rain." ], types:) }
      expect(novel.drafts.last.chapters.map(&:display_title)).to eq([ "Scene 1" ])
    end

    let(:text) { "Prologue\n\nLong ago.\n\nChapter 1\n\nThe lamp went out.\n\nChapter 2\n\nShe climbed." }

    it "can start a new draft, hidden from readers" do
      upload = create_upload(text)
      expect { upload.convert("new") }.to change(novel.drafts, :count).by(1)
      chapters = novel.drafts.reload.last.chapters
      expect(chapters.map { |chapter| [ chapter.position, chapter.title, chapter.body_html ] }).to eq([
        [ 0, "Prologue", "<p>Long ago.</p>" ], [ 1, "Chapter 1", "<p>The lamp went out.</p>" ], [ 2, "Chapter 2", "<p>She climbed.</p>" ]
      ])
      expect(chapters.map(&:viewable)).to all(be(false))
      expect(upload.reload).to be_converted
    end

    it "can add to the end of the current one" do
      draft = novel.drafts.last
      draft.chapters.create!(position: 7, title: "Before", body_html: "")
      upload = create_upload("Chapter 8\n\nText.", destination: "current")
      expect { upload.convert("current") }.not_to change(Draft, :count)
      expect(draft.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 7, "Before" ], [ 8, "Chapter 8" ] ])
    end

    it "needs to know which, unless there's no draft yet" do
      expect { create_upload(destination: nil) }.to raise_error(ActiveRecord::RecordInvalid, /Destination must be a new draft or the current one/)
      expect(create_upload(destination: nil, project: Project.create!(writer: users(:one), title: "The Crossing")).destination).to eq("new")
    end

    it "saves nothing if any chapter fails" do
      upload = create_upload(text)
      allow_any_instance_of(Draft).to receive(:add_chapters).and_wrap_original { |add, chapters| add.call(chapters) and raise("a bug") }
      expect {
        expect { ConvertUploadJob.perform_now(upload, "new") }.to raise_error("a bug")
      }.to change(Draft, :count).by(0).and change(Chapter, :count).by(0)
      expect(upload.reload).to have_attributes(status: "failed", failure: "unexpected")
    end

    it "keeps a Word file's formatting" do
      create_upload(file: file_fixture("manuscript.docx").binread).convert("new")
      expect(novel.drafts.last.chapters.first.body_html).to include("<em>never</em>")
    end
  end

  describe "turning a Scrivener project into drafts" do
    let(:novel) { projects(:novel) }
    let(:two_drafts) { [ [ "First try", [ [ "Chapter A", [ [ "1", "Old." ] ] ] ] ], [ "Second try", [ [ "Chapter B", [ [ "2", "New." ] ] ] ] ] ] }

    def titles_by_draft
      novel.drafts.reload.where(number: 3..).map { |draft| draft.chapters.map(&:title) }
    end

    it "makes one draft straight away if there's nothing to choose, even if the writer asked for the current one" do
      upload = create_scrivener_upload([ "Chapter A", [ [ "1", "Text." ] ] ], destination: "current")
      upload.convert(upload.destination)
      expect(upload.reload).to be_converted
      expect(titles_by_draft).to eq([ [ "Chapter A" ] ])
      expect(novel.drafts.last.chapters.first).to have_attributes(body_html: "<p>Text.</p>\n", viewable: false)
    end

    it "keeps the file and waits for the writer if there is" do
      upload = create_scrivener_upload(*two_drafts)
      expect { upload.convert("new") }.not_to change(Draft, :count)
      expect(upload.reload).to be_choosing.and be_unfinished
      expect(upload.folders.map(&:title)).to eq([ "My book", "First try", "Second try" ])
    end

    it "makes a draft from each folder the writer chooses, in Scrivener's order" do
      upload = create_scrivener_upload(*two_drafts)
      perform_enqueued_jobs
      perform_enqueued_jobs { upload.reload.choose([ "ID-Second try:current", "ID-First try:current" ]) }
      expect(upload.reload).to be_converted
      expect(upload.file).not_to be_attached
      expect(titles_by_draft).to eq([ [ "Chapter A" ], [ "Chapter B" ] ])
    end

    it "makes one draft from everything if they'd rather" do
      upload = create_scrivener_upload(*two_drafts)
      perform_enqueued_jobs
      perform_enqueued_jobs { upload.reload.choose([ "DRAFT:current" ]) }
      expect(titles_by_draft).to eq([ [ "Chapter A", "Chapter B" ] ])
    end

    it "makes a draft from snapshots, numbered before the current text" do
      snapshots = { "1" => [ [ "First Draft", "2024-04-08 04:13:57 -0600", "Before." ] ] }
      upload = create_scrivener_upload([ "Chapter A", [ [ "1", "After." ] ] ], [ "Chapter B", [ [ "2", "New." ] ] ], snapshots:)
      perform_enqueued_jobs
      expect(upload.reload).to be_choosing
      perform_enqueued_jobs { upload.choose([ "DRAFT:current", "DRAFT:0" ]) }
      expect(titles_by_draft).to eq([ [ "Chapter A" ], [ "Chapter A", "Chapter B" ] ])
      expect(novel.drafts.last(2).first.chapters.first.body_html).to eq("<p>Before.</p>\n")
    end

    it "leaves a gap in the numbers for each chapter that has no snapshot" do
      chapters = [ "Prologue", "Miles", "Ryan", "Miles again" ].map { |title| [ title, [ [ "#{title} scene", "Now." ] ] ] }
      snapshots = [ "Miles", "Miles again" ].to_h { |title| [ "#{title} scene", [ [ "Second Draft", "2024-04-08 04:13:57 -0600", "Then." ] ] ] }
      upload = create_scrivener_upload(*chapters, snapshots:)
      upload.convert("new", [ "DRAFT:0" ])
      expect(novel.drafts.last.chapters.pluck(:position)).to eq([ 1, 3 ])
      expect(novel.drafts.last.chapters.map(&:display_title)).to eq([ "1. Miles", "3. Miles again" ])
    end

    it "uses the writer's own numbers, if every chapter has one" do
      chapters = [ [ "Chapter 5: Miles", [ [ "a", "Now." ] ] ], [ "Chapter 6: Ryan", [ [ "b", "Now." ] ] ], [ "Chapter 9: Paul", [ [ "c", "Now." ] ] ] ]
      snapshots = [ "a", "c" ].index_with { [ [ "Second Draft", "2024-04-08 04:13:57 -0600", "Then." ] ] }
      upload = create_scrivener_upload(*chapters, snapshots:)
      upload.convert("new", [ "DRAFT:0" ])
      expect(novel.drafts.last.chapters.map(&:display_title)).to eq([ "5. Miles", "9. Paul" ])
    end

    it "compares the new draft with the last one, so nobody waits for that later" do
      upload = create_scrivener_upload([ "Chapter A", [ [ "1", "Text." ] ] ])
      expect(ChapterMatcher).to receive(:new).once.and_call_original
      upload.convert("new")
      expect(upload.reload).to be_converted
    end

    it "only lets them choose once" do
      upload = create_scrivener_upload(*two_drafts)
      upload.convert("new")
      expect { 2.times { upload.choose([ "DRAFT:current" ]) } }.to have_enqueued_job(ConvertUploadJob).once
    end

    it "saves no drafts if one of them fails" do
      upload = create_scrivener_upload(*two_drafts)
      allow_any_instance_of(Draft).to receive(:add_chapters).and_wrap_original do |add, chapters|
        chapters.first[:title] == "Chapter B" ? raise("a bug") : add.call(chapters)
      end
      expect {
        expect { ConvertUploadJob.perform_now(upload, "new", [ "ID-First try:current", "ID-Second try:current" ]) }.to raise_error("a bug")
      }.not_to change(Draft, :count)
      expect(upload.reload).to be_failed
    end

    it "says when it can't be read, and deletes the file" do
      upload = create_upload(file: "not a zip", filename: "book.zip")
      upload.convert("new")
      expect(upload.reload).to have_attributes(status: "failed", failure: "unreadable")
      expect(upload.file).not_to be_attached
    end
  end

  it "deletes the file once it's converted" do
    upload = create_upload
    key = upload.file.key
    upload.convert("new")
    expect(storage.exist?(key)).to be(false)
    expect(ActiveStorage::Blob.where(key:)).to be_empty
  end

  it "deletes the file when it can't be converted, and says why" do
    upload = create_upload(file: "not a Word file")
    key = upload.file.key
    upload.convert("new")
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

  describe ".clear_left_behind" do
    it "fails an upload that was cut off, and deletes its file" do
      upload = create_upload
      upload.converting!
      key = upload.file.key
      travel(31.minutes) { described_class.clear_left_behind }
      expect(upload.reload).to be_failed
      expect(storage.exist?(key)).to be(false)
    end

    it "deletes a Scrivener project if the writer never chose what to import, and says so" do
      upload = create_upload
      upload.choosing!
      travel(31.minutes) { described_class.clear_left_behind }
      expect(upload.reload.failure_message).to include("nobody chose what to import")
      expect(upload.file).not_to be_attached
    end

    it "deletes a file left by a conversion that worked" do
      upload = create_upload
      upload.converted!
      travel(31.minutes) { described_class.clear_left_behind }
      expect(upload.reload).to be_converted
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
