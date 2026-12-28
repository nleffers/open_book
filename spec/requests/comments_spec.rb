require "rails_helper"

RSpec.describe "Comments", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }

  # Sent the way Turbo sends a form.
  def comment_on(chapter, **fields)
    post project_draft_chapter_comments_path(novel, chapter.draft.number, chapter.position),
      params: { comment: { body: "Lovely", start_offset: 4, end_offset: 8 }.merge(fields) },
      headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
  end

  # The form that comes back in place of the one that was sent.
  def new_form
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    Nokogiri::HTML5.fragment(response.body).at_css('turbo-stream[action="replace"][target="comment_form"] template')
  end

  it "saves a reader's comment under their readership, and sends back an empty form on the same passage" do
    sign_in_as users(:two)
    expect { comment_on chapters(:opening) }.to change(Comment, :count).by(1)
    expect(Comment.last).to have_attributes(chapter: chapters(:opening), readership: readerships(:reader), body: "Lovely",
      start_offset: 4, end_offset: 8)
    form = new_form.at_css("form")
    expect(form["action"]).to eq("/projects/#{novel.id}/drafts/1/chapters/1/comments")
    expect(form.at_css("input[name=_method]")).to be_nil
    expect(form.at_css("[name='comment[start_offset]']")["value"]).to eq("4")
    expect(form.at_css("[name='comment[end_offset]']")["value"]).to eq("8")
    expect(form.at_css("textarea").text).to be_blank
  end

  it "saves the writer's comment with no readership, on any chapter" do
    sign_in_as users(:one)
    expect { comment_on chapters(:storm) }.to change(Comment, :count).by(1)
    expect(Comment.last).to have_attributes(chapter: chapters(:storm), readership: nil)
    expect(new_form.at_css("form")["action"]).to eq("/projects/#{novel.id}/drafts/1/chapters/2/comments")
  end

  it "ignores a readership or chapter sent with the comment" do
    sign_in_as users(:one)
    comment_on chapters(:opening), readership_id: readerships(:reader).id, chapter_id: chapters(:storm).id
    expect(Comment.last).to have_attributes(chapter: chapters(:opening), readership: nil)
  end

  it "says what's wrong in the form, keeps what was typed, and saves nothing" do
    sign_in_as users(:two)
    expect { comment_on chapters(:opening), body: "Hm", end_offset: 4 }.not_to change(Comment, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(new_form.text).to include("End offset must be greater than 4")
    expect(new_form.at_css("textarea").text.strip).to eq("Hm")
  end

  it "turns away a comment that isn't a set of fields" do
    sign_in_as users(:two)
    expect { post project_draft_chapter_comments_path(novel, 1, 1), params: { comment: "Lovely" } }.not_to change(Comment, :count)
    expect(response).to have_http_status(:bad_request)
  end

  describe "changing a comment" do
    let(:opening) { chapters(:opening) }
    let!(:readers) { opening.comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8) }
    let!(:writers) { opening.comments.create!(readership: nil, body: "Wait and see", start_offset: 4, end_offset: 8) }

    def path_for(comment) = project_draft_chapter_comment_path(novel, 1, comment.chapter.position, comment)

    def edit(comment, path: path_for(comment), **fields)
      patch path, params: { comment: { body: "Changed" }.merge(fields) }, headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    end

    def remove(comment, path: path_for(comment))
      delete path, headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    end

    # What comes back for every copy of the comment on the page with that class.
    def update_for(css_class)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      Nokogiri::HTML5.fragment(response.body).at_css(%(turbo-stream[action="update"][targets=".#{css_class}"] template))
    end

    it "lets a reader and the writer edit their own, and sends back the new text and a closed form" do
      { users(:two) => readers, users(:one) => writers }.each do |user, comment|
        sign_in_as user
        edit comment
        expect(comment.reload.body).to eq("Changed")
        expect(update_for("body_comment_#{comment.id}").text).to include("Changed", "(edited)")
        own = update_for("own_comment_#{comment.id}")
        expect(own.at_css("details")["open"]).to be_nil
        expect(own.at_css("textarea").text.strip).to eq("Changed")
      end
    end

    it "only changes the text" do
      sign_in_as users(:two)
      edit readers, start_offset: 0, end_offset: 30, readership_id: nil
      expect(readers.reload).to have_attributes(body: "Changed", start_offset: 4, end_offset: 8, readership: readerships(:reader))
    end

    it "keeps the form open, with what's wrong, when there's nothing in it" do
      sign_in_as users(:two)
      edit readers, body: " "
      expect(response).to have_http_status(:unprocessable_content)
      expect(readers.reload.body).to eq("Why twice?")
      own = update_for("own_comment_#{readers.id}")
      expect(own.at_css("details")["open"]).to be_present
      expect(own.text).to include("Body can't be blank")
    end

    it "lets a reader and the writer delete their own, and sends back the note" do
      sign_in_as users(:two)
      remove readers
      expect(update_for("content_comment_#{readers.id}").text.strip).to eq("This comment was deleted by the commenter.")
      expect(readers.reload).to be_deleted

      sign_in_as users(:one)
      expect { remove writers }.to change(Comment, :count).from(2).to(0)
      expect(response).to have_http_status(:ok)
    end

    it "shows the note, and nothing to press, when the page is opened later" do
      sign_in_as users(:two)
      remove readers
      get project_draft_chapter_path(novel, 1, 1)
      note = Nokogiri::HTML5(response.body).at_css("#comment_#{readers.id}")
      expect(note.at_css("time")["datetime"]).to eq(readers.created_at.iso8601)
      expect(note.text.squish).to match(/\AQuiet Heron \w{3} \d+, \d{4}, \d+:\d\d [AP]M UTC This comment was deleted by the commenter\.\z/)
      expect(note.css("form")).to be_empty
    end

    it "refuses anyone else's, the writer included" do
      { users(:one) => readers, users(:two) => writers }.each do |user, comment|
        sign_in_as user
        expect { edit comment }.not_to change { comment.reload.attributes }
        expect(response).to have_http_status(:not_found)
        expect { remove comment }.not_to change { comment.reload.attributes }
        expect(response).to have_http_status(:not_found)
      end
    end

    it "refuses a deleted one" do
      readers.remove!
      sign_in_as users(:two)
      expect { edit readers }.not_to change { readers.reload.attributes }
      expect(response).to have_http_status(:not_found)
      expect { remove readers }.not_to change { readers.reload.attributes }
      expect(response).to have_http_status(:not_found)
    end

    it "refuses a reader who left, even once they're invited back" do
      readerships(:reader).remove!
      sign_in_as users(:two)
      expect { edit readers }.not_to change { readers.reload.attributes }
      expect(response).to have_http_status(:not_found)

      novel.readerships.create!(user: users(:two))
      expect { edit readers }.not_to change { readers.reload.attributes }
      expect(response).to have_http_status(:not_found)
    end

    it "works on Open Mic, for the reader's own only" do
      posting = Posting.create!(chapter: opening)
      own = opening.comments.create!(readership: posting.readership_for(users(:four)), body: "Me too", start_offset: 4, end_offset: 8)
      sign_in_as users(:four)

      edit own, path: posting_comment_path(posting, own)
      expect(own.reload.body).to eq("Changed")
      expect(update_for("own_comment_#{own.id}").at_css("form")["action"]).to eq("/open_mic/#{posting.id}/comments/#{own.id}")
      remove own, path: posting_comment_path(posting, own)
      expect(own.reload).to be_deleted

      [ readers, writers ].each do |comment|
        expect { remove comment, path: posting_comment_path(posting, comment) }.not_to change { comment.reload.attributes }
        expect(response).to have_http_status(:not_found)
      end
    end

    it "is signed-in people only" do
      expect { remove readers }.not_to change { readers.reload.attributes }
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "a comment's buttons" do
    let(:opening) { chapters(:opening) }
    let!(:authors) { opening.comments.create!(body: "Mine", start_offset: 4, end_offset: 8) }
    let!(:readers) { opening.comments.create!(readership: readerships(:reader), body: "Theirs", start_offset: 4, end_offset: 8) }

    def buttons(comment)
      Nokogiri::HTML5(response.body).css("#comment_#{comment.id}").css("summary, form > button, [data-report-link] a").map(&:text)
    end

    it "are only the ones the person looking can use" do
      sign_in_as users(:one)
      get project_draft_chapter_path(novel, 1, 1)
      expect(buttons(authors)).to eq([ "Edit", "Delete" ])
      expect(buttons(readers)).to eq([ "Report", "Ban" ])

      sign_in_as users(:two)
      get project_draft_chapter_path(novel, 1, 1)
      expect(buttons(authors)).to eq([ "Agree", "Disagree", "Report" ])
      expect(buttons(readers)).to eq([ "Edit", "Delete" ])

      sign_in_as users(:four)
      get posting_path(Posting.create!(chapter: opening))
      expect([ authors, readers ].map { |comment| buttons(comment) }).to all(eq([ "Agree", "Disagree", "Report" ]))
    end

    it "are all there in a live update, which goes to everyone" do
      [ authors, readers ].each do |comment|
        html = ApplicationController.render(Comments::CommentComponent.new(comment:, for_writer: false, live: true), layout: false)
        expect(Nokogiri::HTML5.fragment(html).css("summary, form > button, [data-report-link] a").map(&:text)).to eq([ "Agree", "Disagree", "Report", "Edit", "Delete" ])
      end
    end
  end

  describe "posting too fast" do
    let(:cache) { ActiveSupport::Cache::MemoryStore.new }

    # The test environment has no cache, so this gives the limit one.
    before { allow(ApplicationController.cache_store).to receive(:increment) { |*args, **options| cache.increment(*args, **options) } }

    it "is more than 20 in 3 minutes, in private and on Open Mic together, and keeps what they typed" do
      posting = Posting.create!(chapter: chapters(:opening))
      sign_in_as users(:two)
      19.times { comment_on chapters(:opening) }
      post posting_comments_path(posting), params: { comment: { body: "Lovely", start_offset: 4, end_offset: 8 } }, as: :turbo_stream
      expect(Comment.count).to eq(20)

      expect { comment_on chapters(:opening), body: "One more" }.not_to change(Comment, :count)
      expect(response).to have_http_status(:too_many_requests)
      expect(new_form.at_css("[role=alert]").text).to eq("Try again in a few minutes.")
      expect(new_form.at_css("textarea").text.strip).to eq("One more")
      expect(new_form.at_css("form")["action"]).to eq("/projects/#{novel.id}/drafts/1/chapters/1/comments")
      expect(new_form.at_css("[name='comment[start_offset]']")["value"]).to eq("4")
      expect(new_form.at_css("[name='comment[end_offset]']")["value"]).to eq("8")

      patch project_draft_chapter_comment_path(novel, 1, 1, Comment.last), params: { comment: { body: "Edited" } }, as: :turbo_stream
      expect(response).to have_http_status(:ok)

      travel 3.minutes + 1.second
      expect { comment_on chapters(:opening) }.to change(Comment, :count).by(1)
    end

    it "is counted by account, not by network" do
      sign_in_as users(:two)
      21.times { comment_on chapters(:opening) }
      sign_in_as users(:one)
      expect { comment_on chapters(:opening) }.to change(Comment, :count).by(1)
    end
  end

  describe "people who can't see the chapter" do
    it "is a hidden chapter to a reader" do
      sign_in_as users(:two)
      expect { comment_on chapters(:storm) }.not_to change(Comment, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "is any chapter to a removed reader or a stranger" do
      [ users(:three), users(:four) ].each do |user|
        sign_in_as user
        expect { comment_on chapters(:opening) }.not_to change(Comment, :count)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "is any chapter when signed out" do
      expect { comment_on chapters(:opening) }.not_to change(Comment, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end
end
