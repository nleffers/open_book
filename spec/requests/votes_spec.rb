require "rails_helper"

RSpec.describe "Votes", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:comment) { chapters(:opening).comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

  def vote_path_for(comment)
    project_draft_chapter_comment_vote_path(novel, comment.chapter.draft.number, comment.chapter.position, comment)
  end

  # Sent the way Turbo sends a button_to form.
  def vote_on(comment, agree)
    patch vote_path_for(comment), params: { vote: { agree: } }, headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
  end

  def take_back(comment)
    delete vote_path_for(comment), headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
  end

  # The buttons that come back, for every copy of the comment on the page.
  def buttons
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    stream = Nokogiri::HTML5.fragment(response.body).at_css(%(turbo-stream[action="update"][targets=".vote_comment_#{comment.id}"]))
    stream.at_css("template").css("button").to_h { |button| [ button.text, button["aria-pressed"] ] }
  end

  it "lets a reader agree, change to disagree, and take it back" do
    sign_in_as users(:two)

    expect { vote_on comment, true }.to change(Vote, :count).by(1)
    expect(Vote.last).to have_attributes(comment:, readership: readerships(:reader), agree: true)
    expect(buttons).to eq("Agree" => "true", "Disagree" => "false")

    expect { vote_on comment, false }.not_to change(Vote, :count)
    expect(Vote.last.agree).to be(false)
    expect(buttons).to eq("Agree" => "false", "Disagree" => "true")

    expect { take_back comment }.to change(Vote, :count).by(-1)
    expect(buttons).to eq("Agree" => "false", "Disagree" => "false")
  end

  it "shows a reader their own vote when they open the page, not anyone else's" do
    comment.votes.create!(readership: Posting.create!(chapter: comment.chapter).readership_for(users(:four)), agree: false)
    pressed = -> { Nokogiri::HTML5(response.body).css("button[aria-pressed=true]").map(&:text) - [ "A" ] }
    sign_in_as users(:two)
    get project_draft_chapter_path(novel, 1, 1)
    expect(pressed.()).to be_empty
    comment.votes.create!(readership: readerships(:reader), agree: true)
    get project_draft_chapter_path(novel, 1, 1)
    expect(pressed.()).to eq([ "Agree" ])
  end

  it "doesn't let the writer vote" do
    sign_in_as users(:one)
    expect { vote_on comment, true }.not_to change(Vote, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "doesn't let a reader vote on their own comment" do
    own = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
    sign_in_as users(:two)
    expect { vote_on own, true }.not_to change(Vote, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "turns away a vote that isn't a set of fields" do
    sign_in_as users(:two)
    expect { patch vote_path_for(comment), params: { vote: "agree" } }.not_to change(Vote, :count)
    expect(response).to have_http_status(:bad_request)
  end

  it "doesn't let a reader vote on a deleted comment" do
    chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8)
    comment.remove!
    sign_in_as users(:two)
    expect { vote_on comment, true }.not_to change(Vote, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "only finds a comment through its own chapter" do
    sign_in_as users(:two)
    patch project_draft_chapter_comment_vote_path(novel, 1, chapters(:storm).position, comment), params: { vote: { agree: true } }
    expect(response).to have_http_status(:not_found)
  end

  describe "people who can't see the chapter" do
    it "is a hidden chapter to a reader" do
      hidden = chapters(:storm).comments.create!(readership: nil, body: "Not yet", start_offset: 0, end_offset: 3)
      sign_in_as users(:two)
      expect { vote_on hidden, true }.not_to change(Vote, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "is any chapter to a removed reader or a stranger" do
      [ users(:three), users(:four) ].each do |user|
        sign_in_as user
        expect { vote_on comment, true }.not_to change(Vote, :count)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "is any chapter when signed out" do
      expect { vote_on comment, true }.not_to change(Vote, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end
end
