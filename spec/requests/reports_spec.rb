require "rails_helper"

RSpec.describe "Reporting a comment", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:opening) { chapters(:opening) }

  def html = Nokogiri::HTML5(response.body)
  def comment_by(readership, chapter: opening) = chapter.comments.create!(readership:, body: "Rubbish", start_offset: 4, end_offset: 8)
  def new_path(comment) = new_project_draft_chapter_comment_report_path(novel, 1, comment.chapter.position, comment)
  def path(comment) = project_draft_chapter_comment_report_path(novel, 1, comment.chapter.position, comment)

  it "sends the writer's report of a reader's comment, and then says it's been reported" do
    comment = comment_by(readerships(:reader))
    sign_in_as users(:one)
    get new_path(comment)
    expect(html.at_css("main").text).to include("Quiet Heron", "Rubbish", "isn't told that you reported it")
    expect(html.at_css("main form")["action"]).to eq(path(comment))

    post path(comment), params: { report: { note: "Rude" } }
    expect(response).to redirect_to(new_path(comment))
    expect(Report.sole).to have_attributes(reporter: users(:one), note: "Rude", body: "Rubbish", reported_comment: have_attributes(comment:, commenter: users(:two)))

    follow_redirect!
    expect(html.at_css("main [role=status]").text).to include("You've reported this comment.")
    expect(html.at_css("main form")).to be_nil

    comment.reported_comment.close!
    get new_path(comment)
    expect(html.at_css("main form")).to be_present
  end

  it "sends a reader's report of the writer's comment" do
    comment = comment_by(nil)
    sign_in_as users(:two)
    get new_path(comment)
    expect(html.at_css("main").text).to include("Author isn't told")
    expect(response.body).not_to include(users(:one).email_address)
    post path(comment), params: { report: { note: "" } }
    expect(ReportedComment.sole).to have_attributes(commenter: users(:one), pseudonym: nil)
  end

  it "works on Open Mic, for someone who isn't a reader of the project" do
    posting = Posting.create!(chapter: opening)
    comment = comment_by(readerships(:reader))
    sign_in_as users(:four)
    get new_posting_comment_report_path(posting, comment)
    expect(html.at_css("main p a")["href"]).to eq(posting_path(posting, anchor: "comment_#{comment.id}"))
    post posting_comment_report_path(posting, comment), params: { report: { note: "" } }
    expect(response).to redirect_to(new_posting_comment_report_path(posting, comment))
    expect(Report.sole.reporter).to eq(users(:four))
  end

  it "is Not found for your own comment, a deleted one, or one you can't see" do
    own = comment_by(readerships(:reader))
    deleted = comment_by(nil).tap { _1.update!(body: "", deleted_at: Time.current) }
    hidden = comment_by(nil, chapter: chapters(:storm))
    sign_in_as users(:two)
    [ own, deleted, hidden ].each do |comment|
      get new_path(comment)
      expect(response).to have_http_status(:not_found)
      expect { post path(comment), params: { report: { note: "" } } }.not_to change(Report, :count)
      expect(response).to have_http_status(:not_found)
    end

    sign_in_as users(:three)
    get new_path(own)
    expect(response).to have_http_status(:not_found)
  end

  it "doesn't let the demo report anything, or make it a reader" do
    posting = Posting.create!(chapter: opening)
    comment = comment_by(readerships(:reader))
    users(:four).update!(demo: true)
    sign_in_as users(:four)
    expect {
      get new_posting_comment_report_path(posting, comment)
      post posting_comment_report_path(posting, comment), params: { report: { note: "" } }
    }.not_to change { [ Readership.count, Report.count ] }
  end

  it "is refused after 10 in 3 minutes, by account, and keeps what they typed" do
    # The test environment has no cache, so this gives the limit one.
    cache = ActiveSupport::Cache::MemoryStore.new
    allow(ApplicationController.cache_store).to receive(:increment) { |*args, **options| cache.increment(*args, **options) }
    *first, last = Array.new(11) { comment_by(nil) }
    sign_in_as users(:two)
    first.each { |comment| post path(comment), params: { report: { note: "" } } }
    expect(Report.count).to eq(10)

    expect { post path(last), params: { report: { note: "Rude" } } }.not_to change { [ Report.count, ReportedComment.count ] }
    expect(response).to have_http_status(:too_many_requests)
    expect(html.at_css("#flash, [role=alert]").text).to include("Try again in a few minutes.")
    expect(html.at_css("main textarea").text.strip).to eq("Rude")

    travel 3.minutes + 1.second
    expect { post path(last), params: { report: { note: "Rude" } } }.to change(Report, :count).by(1)

    theirs = Array.new(11) { comment_by(readerships(:reader)) }
    sign_in_as users(:one)
    10.times { |i| post path(theirs[i]), params: { report: { note: "" } } }
    sign_in_as users(:two)
    expect { post path(comment_by(nil)), params: { report: { note: "" } } }.to change(Report, :count).by(1)
  end

  it "has a link on the draft's comments page" do
    comment = comment_by(readerships(:reader))
    sign_in_as users(:one)
    get project_draft_comments_path(novel, 1)
    expect(html.at_css("main a[href='#{new_path(comment)}']").text).to eq("Report")
  end
end
