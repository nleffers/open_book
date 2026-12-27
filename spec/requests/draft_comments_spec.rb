require "rails_helper"

RSpec.describe "A draft's comments", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:opening) { chapters(:opening) }

  def html = Nokogiri::HTML5(response.body)
  def bell = html.at_css("#notification_bell")["aria-label"]
  def listed = html.css("main li").map { |item| item.at_css("p.whitespace-pre-line").text }

  def comment_on(chapter, from, to, body, readership: readerships(:reader))
    chapter.comments.create!(readership:, body:, start_offset: from, end_offset: to)
  end

  def open_comments(**params)
    get project_draft_comments_path(novel, 1, **params)
  end

  describe "the page" do
    it "lists readers' comments from every chapter, newest first, but not the writer's own or deleted ones" do
      comment_on opening, 4, 8, "Why twice?"
      travel 1.minute
      comment_on chapters(:storm), 3, 10, "Which morning?", readership: Posting.create!(chapter: chapters(:storm)).readership_for(users(:four))
      comment_on opening, 4, 8, "Wait and see", readership: nil
      comment_on(opening, 9, 12, "Never mind").remove!

      sign_in_as users(:one)
      open_comments
      expect(listed).to eq([ "Which morning?", "Why twice?" ])
      expect(html.at_css("main").text).to include("Quiet Heron", "two@example.com")
      expect(html.at_css("main").text).not_to include("four@example.com")
    end

    it "links each one to its passage, with the words it's on, even after an emoji" do
      chapter = drafts(:first).chapters.create!(position: 3, title: "Third", body_html: "<p>Hi 😀 there, reader.</p>")
      comment = comment_on(chapter, 6, 11, "Hello")
      sign_in_as users(:one)
      open_comments
      link = html.at_css("main li a")
      expect(link["href"]).to eq("/projects/#{novel.id}/drafts/1/chapters/3#comment_#{comment.id}")
      expect(link.text.squish).to eq("3. Third: there")
    end

    it "cuts the words off at 200 characters, between words" do
      chapter = drafts(:first).chapters.create!(position: 3, body_html: "<p>#{"lighthouse " * 40}</p>")
      comment_on(chapter, 0, 400, "Long")
      sign_in_as users(:one)
      open_comments
      expect(html.at_css("main li q").text).to match(/\A(lighthouse ){17}lighthouse…\z/)
    end

    it "is only for the writer" do
      comment = comment_on(opening, 4, 8, "Why twice?")
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        open_comments
        expect(response).to have_http_status(:not_found)
      end
      expect(comment.reload).to be_unread
    end

    it "says when there are none" do
      sign_in_as users(:one)
      open_comments
      expect(response.body).to include("No comments from readers yet.")
    end
  end

  describe "unread comments" do
    it "are counted for each draft, with when the last one came" do
      later = drafts(:second).chapters.create!(position: 1, title: "The Letter", body_html: "<p>The lamp had gone out again.</p>")
      comment_on(opening, 4, 8, "Why twice?").update_columns(created_at: 3.days.ago)
      comment_on(chapters(:storm), 3, 10, "Which morning?").update_columns(created_at: 2.days.ago)
      comment_on(opening, 4, 8, "Seen it").update_columns(created_at: 1.day.ago, read_at: Time.current)
      comment_on(later, 4, 8, "Better").update_columns(created_at: 5.days.ago)

      sign_in_as users(:one)
      get notifications_path
      expect(html.css("main li").map { |item| item.text.squish })
        .to eq([ "2 unread comments on The Lighthouse, draft 1 2 days ago", "1 unread comment on The Lighthouse, draft 2 5 days ago" ])
    end

    it "are one line in the bell for each draft, until the page has shown them" do
      comment_on opening, 4, 8, "Why twice?"
      comment_on opening, 4, 8, "And why that week?"
      sign_in_as users(:one)

      get notifications_path
      expect(bell).to eq("Notifications, 1 unread")
      expect(html.at_css("main li a").text).to eq("2 unread comments on The Lighthouse, draft 1")
      get project_draft_path(novel, 1)
      expect(html.at_css("main a[href$='/comments']").text).to eq("Comments (2 unread)")

      open_comments
      expect(html.css("main li").map(&:text)).to all(include("Unread"))
      expect(bell).to eq("Notifications")

      open_comments
      expect(html.at_css("main").text).not_to include("Unread")
      get notifications_path
      expect(response.body).to include("No notifications yet.")
      get project_draft_path(novel, 1)
      expect(html.at_css("main a[href$='/comments']").text).to eq("Comments")
    end

    it "on other pages of the list stay unread" do
      (Kaminari.config.default_per_page + 1).times { |number| comment_on opening, 4, 8, "Comment #{number}" }
      sign_in_as users(:one)
      open_comments
      expect(Comment.unread.count).to eq(1)
      open_comments page: 2
      expect(Comment.unread).to be_empty
    end

    it "stay unread in the demo" do
      comment_on opening, 4, 8, "Why twice?"
      users(:one).update!(demo: true)
      sign_in_as users(:one)
      open_comments
      expect(Comment.unread.count).to eq(1)
      get project_draft_chapter_path(novel, 1, 1)
      expect(html.at_css("[data-controller~=passage]")["data-passage-read-url-value"]).to eq("")
    end

    it "are only marked on the writer's chapter page" do
      comment_on opening, 4, 8, "Why twice?"
      { users(:one) => 1, users(:two) => 0 }.each do |user, count|
        sign_in_as user
        get project_draft_chapter_path(novel, 1, 1)
        expect(html.css("[data-passage-target=unread]").size).to eq(count)
      end
    end
  end

  describe "opening a highlight" do
    let!(:comment) { comment_on opening, 4, 8, "Why twice?" }
    let!(:other) { comment_on opening, 9, 12, "Had it?" }
    let!(:elsewhere) { comment_on chapters(:storm), 3, 10, "Which morning?" }

    it "marks only its own comments read" do
      sign_in_as users(:one)
      patch project_draft_chapter_read_comments_path(novel, 1, 1), params: { comment_ids: [ comment.id, elsewhere.id ] }
      expect(response).to have_http_status(:no_content)
      expect(Comment.unread).to contain_exactly(other, elsewhere)
    end

    it "is only for the writer" do
      [ users(:two), users(:four) ].each do |user|
        sign_in_as user
        patch project_draft_chapter_read_comments_path(novel, 1, 1), params: { comment_ids: [ comment.id ] }
        expect(response).to have_http_status(:not_found)
      end
      expect(comment.reload).to be_unread
    end
  end
end
