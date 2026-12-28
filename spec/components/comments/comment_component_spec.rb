require "rails_helper"

RSpec.describe Comments::CommentComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:reader) { readerships(:reader) }
  let(:readers) { chapters(:opening).comments.create!(readership: reader, body: "Why twice?", start_offset: 4, end_offset: 8) }
  let(:writers) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  def buttons = page.all("summary, form > button, [data-report-link] a").map(&:text)

  describe "to the writer" do
    it "has Edit and Delete on their own" do
      render_inline(described_class.new(comment: writers, for_writer: true))
      expect(buttons).to eq([ "Edit", "Delete" ])
    end

    it "has the votes, and Report and Ban, on a reader's" do
      readers.votes.create!(readership: Posting.create!(chapter: chapters(:opening)).readership_for(users(:four)), agree: true)
      render_inline(described_class.new(comment: readers, for_writer: true))
      expect(buttons).to eq([ "Report", "Ban" ])
      expect(page).to have_css(".votes_comment_#{readers.id}", text: "1 agree")
    end

    it "marks a reader's comment until it's been read" do
      render_inline(described_class.new(comment: readers, for_writer: true))
      expect(page).to have_css("[data-passage-target=unread]", visible: :all)

      readers.update!(read_at: Time.current)
      render_inline(described_class.new(comment: readers, for_writer: true))
      expect(page).to have_no_css("[data-passage-target=unread]", visible: :all)
    end
  end

  describe "to a reader" do
    it "has Edit and Delete on their own" do
      render_inline(described_class.new(comment: readers, for_writer: false, viewer: reader))
      expect(buttons).to eq([ "Edit", "Delete" ])
    end

    it "has their vote, and Report, on someone else's, but not who voted or whether it's been read" do
      writers.votes.create!(readership: reader, agree: true)
      render_inline(described_class.new(comment: writers, for_writer: false, viewer: reader))
      expect(buttons).to eq([ "Agree", "Disagree", "Report" ])
      expect(page).to have_button("Agree", class: "btn-comment") { |button| button["aria-pressed"] == "true" }
      expect(page).to have_no_css("[class^=votes_comment], [data-passage-target=unread]", visible: :all)
    end
  end

  it "has both sets of buttons in a live update, which goes to everyone" do
    [ readers, writers ].each do |comment|
      render_inline(described_class.new(comment:, for_writer: false, live: true))
      expect(buttons).to eq([ "Agree", "Disagree", "Report", "Edit", "Delete" ])
    end
  end

  it "sends every button to the posting on Open Mic" do
    posting = Posting.create!(chapter: chapters(:opening))
    render_inline(described_class.new(comment: writers, for_writer: false, posting:, live: true))
    expect(page.all("form").map { _1["action"] } + page.all("a").map { _1["href"] }).to all(start_with("/open_mic/#{posting.id}/"))
  end

  it "is only a note once it's deleted" do
    writers.update!(body: "", deleted_at: Time.current)
    render_inline(described_class.new(comment: writers, for_writer: true))
    expect(page).to have_text("This comment was deleted by the commenter.")
    expect(buttons).to be_empty
  end
end
