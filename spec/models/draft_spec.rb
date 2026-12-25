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

  describe "numbering chapters" do
    let(:draft) { projects(:novel).drafts.create! }

    def add(*titles)
      draft.add_chapters(titles.map { |title| { title:, body_html: "" } })
      draft.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }
    end

    it "uses the writer's numbers, however they write them, and takes them off the titles" do
      expect(add("Chapter 0: Prologue: Anna", "Chapter 1: The Letter", "2: The Storm", "chapter 5 - The Stairs", "7. The Lamp", "Chapter 9 The Boat"))
        .to eq([ [ 0, "Prologue: Anna" ], [ 1, "The Letter" ], [ 2, "The Storm" ], [ 5, "The Stairs" ], [ 7, "The Lamp" ], [ 9, "The Boat" ] ])
    end

    it "keeps a number as the title when there's nothing else in it" do
      expect(add("3", "Chapter 4")).to eq([ [ 3, "3" ], [ 4, "Chapter 4" ] ])
    end

    it "puts them in the order of their numbers" do
      expect(add("Chapter 1: A", "Chapter 3: A", "Chapter 2: B")).to eq([ [ 1, "A" ], [ 2, "B" ], [ 3, "A" ] ])
    end

    it "doesn't need a number on the prologue or epilogue" do
      expect(add("Prologue", "Chapter 1: A", "Chapter 4: B", "Epilogue")).to eq([ [ 0, "Prologue" ], [ 1, "A" ], [ 4, "B" ], [ 5, "Epilogue" ] ])
    end

    it "uses the order they're saved in when there are only titles" do
      expect(add("The Letter", "12 Angry Men", nil)).to eq([ [ 1, "The Letter" ], [ 2, "12 Angry Men" ], [ 3, nil ] ])
    end

    it "does the same, and keeps the whole titles, when the numbers can't all be used" do
      expect(add("Chapter 1: A", "Interlude", "Chapter 2: B")).to eq([ [ 1, "Chapter 1: A" ], [ 2, "Interlude" ], [ 3, "Chapter 2: B" ] ])
      expect(add("Chapter 8: C", "Chapter 8: D").last(2)).to eq([ [ 4, "Chapter 8: C" ], [ 5, "Chapter 8: D" ] ])
    end

    it "fills a gap with a chapter that's added later, unless its number is taken" do
      add("Chapter 1: A", "Chapter 3: C")
      expect(add("Chapter 2: B")).to eq([ [ 1, "A" ], [ 2, "B" ], [ 3, "C" ] ])
      expect(add("Chapter 2: New").last).to eq([ 4, "Chapter 2: New" ])
    end
  end

  it "makes the prologue chapter 0, and numbers the rest after the last one" do
    draft = projects(:novel).drafts.create!
    draft.add_chapters([ { title: "One", body_html: "" }, { title: "Two", body_html: "" } ])
    draft.add_chapters([ { title: "Prologue", body_html: "" }, { title: "Three", body_html: "" } ])
    expect(draft.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 0, "Prologue" ], [ 1, "One" ], [ 2, "Two" ], [ 3, "Three" ] ])
  end

  describe "#whats_new" do
    let(:novel) { projects(:novel) }
    let(:first) { drafts(:first) }
    let(:second) { drafts(:second) }

    def labels(draft)
      draft = described_class.find(draft.id)
      draft.chapters.map { |chapter| [ chapter.title, draft.whats_new[chapter.id] ] }
    end

    def add(draft, *list) = draft.add_chapters(list.map { |title, text| { title:, body_html: "<p>#{text}</p>" } })

    it "is nothing in a project's first draft" do
      expect(first.whats_new).to eq({})
    end

    it "says which chapters are new and updated, and nothing about the ones that are the same" do
      chapters(:storm).update!(viewable: true)
      add second, [ "The Letter", "The lamp had gone out twice that week." ], [ "The Harbour", "Nobody came." ], [ "The Storm", "By noon the stairs were dry." ]
      expect(labels(second)).to eq([ [ "The Letter", nil ], [ "The Harbour", "New" ], [ "The Storm", "Updated" ] ])
    end

    it "counts a chapter readers couldn't see before as new" do
      add second, [ "The Storm", "By morning the stairs were wet." ]
      expect(labels(second)).to eq([ [ "The Storm", "New" ] ])
      chapters(:storm).update!(viewable: true)
      expect(labels(second)).to eq([ [ "The Storm", nil ] ])
    end

    it "skips a draft readers never saw" do
      add second, [ "The Letter", "Something else." ]
      third = novel.drafts.create!
      add third, [ "The Letter", "The lamp had gone out twice that week." ]
      expect(third.earlier_draft).to eq(first)
      expect(labels(third)).to eq([ [ "The Letter", nil ] ])

      second.make_viewable_only(second.chapters.ids)
      expect(labels(third)).to eq([ [ "The Letter", "Updated" ] ])
    end

    it "compares two drafts once, until one of them gets another chapter" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      expect(ChapterMatcher).to receive(:new).twice.and_call_original
      add second, [ "The Letter", "The lamp had gone out." ]
      2.times { expect(labels(second)).to eq([ [ "The Letter", "Updated" ] ]) }
      add second, [ "The Harbour", "Nobody came." ]
      2.times { expect(labels(second)).to eq([ [ "The Letter", "Updated" ], [ "The Harbour", "New" ] ]) }
    end
  end
end
