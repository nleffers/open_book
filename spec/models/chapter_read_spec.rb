require "rails_helper"

RSpec.describe ChapterRead, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:read) { described_class.create!(user: users(:two), chapter: chapters(:opening)) }

  it "only exists once for each person and chapter" do
    read
    expect { described_class.create!(user: users(:two), chapter: chapters(:opening)) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "goes when the chapter's draft is deleted" do
    read
    drafts(:first).destroy!
    expect(described_class.where(id: read.id)).to be_empty
  end

  it "goes when the reader deletes their account" do
    read
    users(:two).destroy!
    expect(described_class.where(id: read.id)).to be_empty
  end

  it "stays if the chapter can't be deleted" do
    read
    expect(chapters(:opening).destroy).to be(false)
    expect(described_class.where(id: read.id)).to exist
  end
end
