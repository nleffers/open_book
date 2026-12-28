require "rails_helper"

RSpec.describe Comments::PassagesComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:comment) { chapters(:opening).comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8) }

  def render_for(readership)
    render_inline(described_class.new(chapter: chapters(:opening), comments: [ comment ], readership:))
  end

  it "gives the writer the text and the comments, and somewhere to say they've been read" do
    render_for(nil)
    expect(page).to have_css("article", text: "The lamp had gone out twice that week.")
    expect(page).to have_css("#comments > #comment_#{comment.id}", visible: :all)
    expect(page.find("[data-passage-read-url-value]")["data-passage-read-url-value"]).to end_with("/read_comments")
    expect(page).to have_no_css("[data-controller=no-copy]")
  end

  it "gives a reader the copy guard, and no way to mark comments read" do
    render_for(readerships(:reader))
    expect(page).to have_css("[data-controller=no-copy] article")
    expect(page.find("[data-controller='passage words']")["data-passage-read-url-value"]).to be_blank
  end
end
