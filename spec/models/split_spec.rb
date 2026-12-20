require "rails_helper"

RSpec.describe Split do
  fixtures :users, :series, :projects, :drafts, :chapters

  let(:novel) { projects(:novel) }
  let(:text) { "For my sister.\n\nChapter 1\n\nThe lamp went out.\n\nChapter 2\n\nShe climbed.\n\nChapter 3" }

  def split(content = text, **choices)
    described_class.new(upload: create_upload(content).tap(&:convert), destination: "new", front: "leave_out", **choices)
  end

  def saved(split)
    expect(split.save).to be(true)
    split.draft.chapters.reload.map { |chapter| [ chapter.position, chapter.title, chapter.body_html ] }
  end

  it "starts a new draft, and keeps a chapter with no text" do
    expect(saved(split)).to eq([ [ 1, "Chapter 1", "<p>The lamp went out.</p>" ], [ 2, "Chapter 2", "<p>She climbed.</p>" ], [ 3, "Chapter 3", "" ] ])
  end

  it "adds to the end of the current draft" do
    draft = novel.drafts.last
    draft.chapters.create!(position: 7, title: "Before", body_html: "")
    expect { saved(split(destination: "current")) }.not_to change(Draft, :count)
    expect(draft.chapters.reload.map(&:position).last(4)).to eq([ 7, 8, 9, 10 ])
  end

  it "can keep the text before the first chapter as a chapter" do
    expect(saved(split(front: "keep")).first(2)).to eq([ [ 1, "Front matter", "<p>For my sister.</p>" ], [ 2, "Chapter 1", "<p>The lamp went out.</p>" ] ])
  end

  it "joins an unticked chapter to the one before it, heading included" do
    expect(saved(split(kept: [ "", "0", "2" ]))).to eq([ [ 1, "Chapter 1", "<p>The lamp went out.</p><p>Chapter 2</p><p>She climbed.</p>" ], [ 2, "Chapter 3", "" ] ])
  end

  it "asks about the text in front of the first chapter that's left" do
    expect(split(front: nil)).not_to be_valid
    expect(split("Chapter 1\n\nOne.\n\nChapter 2\n\nTwo.", front: nil)).to be_valid
    expect(split("Chapter 1\n\nOne.\n\nChapter 2\n\nTwo.", front: nil, kept: [ "1" ])).not_to be_valid
  end

  it "needs a chapter, and a draft to put it in" do
    expect(split(kept: [ "" ]).tap(&:valid?).errors.full_messages).to eq([ "Tick at least one chapter" ])
    expect(split(destination: "older")).not_to be_valid

    empty = Project.create!(writer: users(:one), title: "The Crossing")
    upload = create_upload(project: empty).tap(&:convert)
    expect(described_class.new(upload:, destination: "current")).not_to be_valid
  end

  it "saves nothing if any of it fails" do
    split = split()
    allow(split.upload).to receive(:destroy!).and_raise(ActiveRecord::RecordNotDestroyed)
    expect { split.save }.to raise_error(ActiveRecord::RecordNotDestroyed)
    expect(novel.reload.drafts.where.not(id: drafts.map(&:id))).to be_empty
    expect(Upload.exists?(split.upload.id)).to be(true)
  end
end
