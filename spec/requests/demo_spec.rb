require "rails_helper"

RSpec.describe "The demo", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:demo) { users(:one).tap { _1.update!(email_address: "demo@example.com", demo: true) } }

  def html = Nokogiri::HTML5(response.body)

  it "offers Try the demo on the sign-in page, once there's a demo writer" do
    get new_session_path
    expect(html.at_css("form[action='/demo_session']")).to be_nil

    demo
    get new_session_path
    expect(html.at_css("form[action='/demo_session'] button").text).to eq("Try the demo")
  end

  it "signs in as the demo writer without a password" do
    demo
    post demo_session_path
    expect(response).to redirect_to(root_path)
    get project_path(projects(:novel))
    expect(response).to have_http_status(:ok)
  end

  it "says so if the demo isn't set up" do
    post demo_session_path
    expect(response).to redirect_to(new_session_path)
    expect(flash[:alert]).to eq("The demo isn't set up.")
  end

  it "can't change anything, but can sign out" do
    demo
    post demo_session_path
    expect { post projects_path, params: { project: { title: "New" } } }.not_to change(Project, :count)
    expect(flash[:alert]).to eq("The demo can't change anything.")
    expect { patch project_path(projects(:novel)), params: { project: { title: "Changed" } } }.not_to change { projects(:novel).reload.title }
    expect { post project_invitations_path(projects(:novel)), params: { invitation: { email_address: "someone@example.com" } } }.not_to change(Invitation, :count)

    delete session_path
    expect(response).to redirect_to(new_session_path)
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "doesn't try to mark comments read, as the writer's own page does" do
    read_url = -> { html.at_css("[data-controller~=passage]")["data-passage-read-url-value"] }
    sign_in_as users(:one)
    get project_draft_chapter_path(projects(:novel), 1, 1)
    expect(read_url.()).to eq(project_draft_chapter_read_comments_path(projects(:novel), 1, 1))
    demo
    get project_draft_chapter_path(projects(:novel), 1, 1)
    expect(read_url.()).to be_blank
  end

  it "opens its own Open Mic posting, but not someone else's" do
    own = Posting.create!(chapter: chapters(:opening))
    demo
    post demo_session_path
    get posting_path(own)
    expect(response).to have_http_status(:ok)

    users(:four).projects.create!(title: "Someone else's").drafts.create!.add_chapters([ { title: "One", body_html: "<p>Theirs.</p>" } ])
    theirs = Posting.create!(chapter: Chapter.last)
    expect { get posting_path(theirs) }.not_to change(Readership, :count)
    expect(response).to redirect_to(postings_path)
  end
end
