require "rails_helper"

RSpec.describe "Chapters", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def status_for(user, position)
    sign_in_as user
    get project_draft_chapter_path(projects(:novel), 1, position)
    response.status
  end

  it "shows the writer every chapter" do
    expect([ 1, 2 ].map { |position| status_for(users(:one), position) }).to eq([ 200, 200 ])
  end

  it "shows a reader a viewable chapter, but not a hidden one" do
    expect(status_for(users(:two), 1)).to eq(200)
    expect(response.body).to include("The Letter")
    expect(status_for(users(:two), 2)).to eq(404)
  end

  it "isn't found by a removed reader or a stranger" do
    expect(status_for(users(:three), 1)).to eq(404)
    expect(status_for(users(:four), 1)).to eq(404)
  end

  it "doesn't show the text yet, because it isn't sanitized (#18)" do
    status_for(users(:one), 1)
    expect(response.body).not_to include("The lamp had gone out")
  end

  it "falls back to the position when there's no title" do
    chapters(:opening).update!(title: "")
    status_for(users(:two), 1)
    expect(response.body).to include("Chapter 1")
  end
end
