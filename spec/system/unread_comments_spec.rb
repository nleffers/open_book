require "rails_helper"

RSpec.describe "Unread comments", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # New comments and the bell's count arrive through broadcast jobs, so jobs run as soon as they're queued.
  around { |example| perform_enqueued_jobs { example.run } }

  let(:novel) { projects(:novel) }
  let!(:chapter) do
    drafts(:first).chapters.create!(position: 3, viewable: true,
      body_html: "<p>The lamp had gone out twice that week.</p>" + "<p>Rain fell.</p>" * 60 + "<p>The gull waited.</p>")
  end

  def comment_on(words, body, readership: readerships(:reader))
    start = chapter.text.index(words)
    chapter.comments.create!(readership:, body:, start_offset: start, end_offset: start + words.length)
  end

  def sign_in_as(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
  end

  def open_chapter
    visit project_draft_chapter_path(novel, 1, 3)
    expect(page).to have_css("article")
    expect(page).to have_no_css("turbo-cable-stream-source:not([connected])", visible: :all)
  end

  # Moves the pointer over some words, or to the corner of the chapter.
  def hover_over(words)
    page.execute_script(<<~JS, words)
      const article = document.querySelector("article")
      const range = document.createRange()
      const walker = document.createTreeWalker(article, NodeFilter.SHOW_TEXT)
      for (let node = walker.nextNode(); node; node = walker.nextNode()) {
        const at = node.data.indexOf(arguments[0])
        if (at === -1) continue
        range.setStart(node, at)
        range.setEnd(node, at + arguments[0].length)
        break
      }
      const { left, top, width, height } = range.getBoundingClientRect()
      article.dispatchEvent(new MouseEvent("mousemove", { clientX: left + width / 2, clientY: top + height / 2, bubbles: true }))
    JS
  end

  def highlighted(name)
    page.evaluate_script("[ 1, 2, 3 ].flatMap((layer) => [ ...CSS.highlights.get(`${arguments[0]}-${layer}`) ].map((range) => range.toString()))", name)
  end

  # Waits, because highlights aren't in the page's HTML.
  def expect_highlights(unread:, read:)
    page.document.synchronize(5, errors: [ RSpec::Expectations::ExpectationNotMetError ]) do
      expect(unread: highlighted("comment-unread"), read: highlighted("comment")).to eq(unread:, read:)
    end
  end

  def have_bell(label) = have_css("#notification_bell[aria-label='#{label}']")

  it "have their own highlight, until the writer hovers over it, and then the bell is clear too" do
    comment_on "lamp", "Why twice?"
    comment_on "twice", "Hm", readership: nil
    sign_in_as users(:one)
    open_chapter
    expect(page).to have_bell("Notifications, 1 unread")
    expect_highlights unread: [ "lamp" ], read: [ "twice" ]
    expect(page).to have_css("[data-passage-target=passages] button", text: "“lamp”, 1 comment, 1 unread", visible: :all)

    hover_over "lamp"
    expect(page).to have_css("[role=dialog]", text: "Why twice?")
    expect(page).to have_bell("Notifications")
    expect_highlights unread: [], read: [ "lamp", "twice" ]
    expect(page).to have_css("[data-passage-target=passages] button", exact_text: "“lamp”, 1 comment", visible: :all)

    open_chapter
    expect_highlights unread: [], read: [ "lamp", "twice" ]
  end

  it "arrive live, turn a read highlight back, and go if they're deleted" do
    comment_on("lamp", "Why twice?").update_columns(read_at: Time.current)
    sign_in_as users(:one)
    open_chapter
    expect_highlights unread: [], read: [ "lamp" ]

    comment = comment_on("lamp", "And why that week?")
    expect(page).to have_bell("Notifications, 1 unread")
    expect_highlights unread: [ "lamp" ], read: []
    comment.remove!
    expect(page).to have_bell("Notifications")
    expect_highlights unread: [], read: [ "lamp" ]
  end

  it "are read at once if they arrive in a box the writer has open" do
    comment_on "lamp", "Why twice?"
    sign_in_as users(:one)
    open_chapter
    hover_over "lamp"
    expect(page).to have_bell("Notifications")
    comment = comment_on("lamp", "And why that week?")
    expect(page).to have_css("[role=dialog] li", count: 2)
    expect(page).to have_bell("Notifications")
    page.document.synchronize(5, errors: [ RSpec::Expectations::ExpectationNotMetError ]) { expect(comment.reload).not_to be_unread }
  end

  it "look like any other to a reader" do
    comment_on "lamp", "Why twice?"
    sign_in_as users(:two)
    open_chapter
    expect_highlights unread: [], read: [ "lamp" ]
  end

  it "lead from the bell to the page, and from there to the passage with its box open" do
    sign_in_as users(:one)
    expect(page).to have_bell("Notifications")
    comment_on "gull", "Which gull?"
    expect(page).to have_bell("Notifications, 1 unread")
    find("#notification_bell").click
    click_on "1 unread comment on The Lighthouse, draft 1"
    expect(page).to have_css("h1", text: "Comments")
    expect(page).to have_text("Unread")
    expect(page).to have_bell("Notifications")

    click_on "gull"
    expect(page).to have_css("[role=dialog]", text: "Which gull?")
    # It's 60 paragraphs down. Turbo scrolls too, after the box opens.
    sleep 0.5
    expect(page.evaluate_script("[...CSS.highlights.get('comment-active')][0].getBoundingClientRect().top")).to be_between(0, 900)
    expect(page.evaluate_script("(({ top, bottom }) => top >= 0 && bottom <= innerHeight)(document.querySelector('[role=dialog]').getBoundingClientRect())")).to be(true)
    expect(page.evaluate_script("document.activeElement.getAttribute('aria-label')")).to eq("Comments")

    find("body").send_keys(:escape)
    expect(page).to have_no_css("[role=dialog]")
  end

  it "aren't marked read by the pointer passing over a link to the page" do
    comment = comment_on("lamp", "Why twice?")
    sign_in_as users(:one)
    visit project_draft_path(novel, 1)
    find("a", text: "Comments (1 unread)").hover
    sleep 0.5 # Turbo would load the page after 0.1 seconds.
    expect(comment.reload).to be_unread
  end

  it "are marked read from the writer's own Open Mic page too" do
    comment = comment_on("lamp", "Why twice?")
    sign_in_as users(:one)
    visit posting_path(Posting.create!(chapter:))
    expect_highlights unread: [ "lamp" ], read: []
    hover_over "lamp"
    expect(page).to have_bell("Notifications")
    expect(comment.reload).not_to be_unread
  end
end
