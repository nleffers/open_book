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
