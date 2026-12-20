require "rails_helper"

RSpec.describe Draft, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters

  it "gets the next number in its project" do
    expect(projects(:novel).drafts.create!.number).to eq(3)
    expect(projects(:sequel).drafts.create!.number).to eq(1)
  end

  describe "after drafts are deleted" do
    let(:project) { projects(:novel) }
    before { project.drafts.create! }

    def next_number_after_deleting(*numbers)
      project.drafts.where(number: numbers).destroy_all
      project.drafts.create!.number
    end

    it "never reuses a number" do
      expect(next_number_after_deleting(2)).to eq(4)
      expect(next_number_after_deleting(4)).to eq(5)
      expect(next_number_after_deleting(1, 3, 5)).to eq(6)
      expect(project.drafts.reload.map(&:number)).to eq([ 6 ])
    end
  end

  it "doesn't use up a number when saving fails" do
    Draft.transaction(requires_new: true) do
      projects(:novel).drafts.create!
      raise ActiveRecord::Rollback
    end
    expect(projects(:novel).drafts.create!.number).to eq(3)
  end

  it "lists its chapters by position, not by when they were created" do
    drafts(:second).chapters.create!(position: 2, body_html: "<p>Second</p>")
    drafts(:second).chapters.create!(position: 1, body_html: "<p>First</p>")
    expect(drafts(:second).chapters.reload.map(&:position)).to eq([ 1, 2 ])
  end

  it "deletes its chapters, and leaves the project's other drafts" do
    drafts(:first).destroy!
    expect(Chapter.count).to eq(0)
    expect(projects(:novel).drafts).to eq([ drafts(:second) ])
  end

  it "makes the prologue chapter 0, and numbers the rest after the last one" do
    draft = projects(:novel).drafts.create!
    draft.add_chapters([ { title: "One", body_html: "" }, { title: "Two", body_html: "" } ])
    draft.add_chapters([ { title: "Prologue", body_html: "" }, { title: "Three", body_html: "" } ])
    expect(draft.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 0, "Prologue" ], [ 1, "One" ], [ 2, "Two" ], [ 3, "Three" ] ])
  end
end
