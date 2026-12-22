require "rails_helper"

RSpec.describe Posting, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:posting) { Posting.create!(chapter: chapters(:storm)) }

  it "is one per chapter" do
    posting
    expect(Posting.new(chapter: chapters(:storm))).not_to be_valid
  end

  it "stores the title stripped, and a blank one as none" do
    expect(Posting.new(title: "  Night shift ").title).to eq("Night shift")
    expect(Posting.new(title: "  ").title).to be_nil
  end

  it "is by Anonymous unless the writer shows their pen name, or their name without one" do
    expect(posting.byline).to eq("Anonymous")
    posting.update!(show_pen_name: true)
    expect(posting.byline).to eq("Ada One")
    users(:one).update!(pen_name: "A. Keeper")
    expect(posting.reload.byline).to eq("A. Keeper")
  end

  describe "who someone reads and comments as" do
    it "is nobody for the writer" do
      expect(posting.readership_for(users(:one))).to be_nil
    end

    it "is an invited reader's own reader record" do
      expect { expect(posting.readership_for(users(:two))).to eq(readerships(:reader)) }.not_to change(Readership, :count)
    end

    it "is a new Open Mic reader record for anyone else, with a pseudonym no reader of the project has had, then the same one" do
      readership = posting.readership_for(users(:four))
      expect(readership).to have_attributes(project: novel, user: users(:four), open_mic: true)
      expect(readership.pseudonym).not_to be_in([ "Quiet Heron", "Amber Finch" ])
      expect(posting.readership_for(users(:four))).to eq(readership)
    end

    it "is a new one for a removed reader, like being added back" do
      readership = posting.readership_for(users(:three))
      expect(readership).not_to eq(readerships(:removed))
      expect(readership.pseudonym).not_to eq("Amber Finch")
    end
  end

  describe "an Open Mic reader" do
    before { posting.readership_for(users(:four)) }

    it "can't open the project, its drafts or its chapters" do
      expect(Project.visible_to(users(:four))).to be_empty
      expect(Draft.visible_to(users(:four))).to be_empty
      expect(Chapter.visible_to(users(:four))).to be_empty
    end

    it "isn't one of the project's readers, so isn't notified and can be invited" do
      expect(novel.reading_users).not_to include(users(:four))
      expect { drafts(:first).notify_readers(new_draft: false) }.not_to change { users(:four).readerships.first.notifications.count }
      expect(novel.invitations.new(email_address: "four@example.com")).to be_valid
    end

    it "keeps their pseudonym when they accept an invite" do
      pseudonym = users(:four).readerships.first.pseudonym
      readership = novel.invitations.create!(email_address: "four@example.com").accept(users(:four))
      expect(readership).to have_attributes(pseudonym:, open_mic: false)
      expect(Project.visible_to(users(:four))).to eq([ novel ])
    end
  end

  it "leaves the chapter's comments when it's taken off Open Mic" do
    comment = chapters(:storm).comments.create!(readership: posting.readership_for(users(:four)), body: "Wet stairs", start_offset: 0, end_offset: 2)
    posting.destroy!
    expect(comment.reload).to be_persisted
  end
end
