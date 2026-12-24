require "rails_helper"

RSpec.describe "Commenting with only the keyboard", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # New comments reach the page through a broadcast job, so jobs run as soon as they're queued.
  around { |example| perform_enqueued_jobs { example.run } }

  let(:novel) { projects(:novel) }
  let!(:chapter) do
    novel.drafts.first.chapters.create!(position: 3, viewable: true,
      body_html: "<p>The lamp had gone out twice that week.</p><p>She didn't re<em>light</em> it.</p>" + "<p>Rain fell.</p>" * 60 + "<p>The gull waited.</p>")
  end

  def comment_on(words, body, readership: nil)
    start = chapter.text.index(words)
    chapter.comments.create!(readership:, body:, start_offset: start, end_offset: start + words.length)
  end

  def open_as(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
    visit project_draft_chapter_path(novel, 1, 3)
    expect(page).to have_css("article")
    expect(page).to have_no_css("turbo-cable-stream-source:not([connected])", visible: :all)
  end

  def press(*keys) = page.driver.browser.action.send_keys(*keys).perform
  def press_with_shift(key) = page.driver.browser.action.key_down(:shift).send_keys(key).key_up(:shift).perform
  def focused = page.evaluate_script("document.activeElement.getAttribute('aria-label') || document.activeElement.innerText || document.activeElement.value")
  def box = find("[role=dialog]")
  def chosen = page.evaluate_script("getSelection().toString()")
  def lit = page.evaluate_script("[...CSS.highlights.get('comment-active')].map((range) => range.toString())")
  def said = find("[data-passage-target=status]", visible: :all).text(:all)

  # Tabs until the keyboard is on something, as someone would.
  def tab_to(name)
    stops = Array.new(40) { press(:tab) || focused.tap { |stop| return if stop == name } }
    raise "Never got to #{name}, only #{stops}"
  end

  def scroll_position = page.evaluate_script("scrollY")

  describe "reading" do
    before do
      comment_on "gull", "Which gull?"
      comment_on "lamp", "Why twice?", readership: readerships(:reader)
      comment_on "lamp", "Wait and see"
      open_as users(:two)
    end

    it "goes through the passages in the order of the text, showing each one" do
      tab_to "“lamp”, 2 comments"
      expect(lit).to eq([ "lamp" ])
      press :tab
      expect(focused).to eq("“gull”, 1 comment")
      expect(lit).to eq([ "gull" ])
      # It's 60 paragraphs down.
      expect(page.evaluate_script("[...CSS.highlights.get('comment-active')][0].getBoundingClientRect().top")).to be_between(0, 900)
      press :tab
      expect(focused).to eq("Chapter text")
      expect(lit).to be_empty
    end

    it "opens a passage's box with Enter, and goes back to the passage with Escape" do
      tab_to "“lamp”, 2 comments"
      press :enter
      expect(box).to have_text("Wait and see")
      expect(focused).to eq("Comments")
      press :escape
      expect(page).to have_no_css("[role=dialog]")
      expect(focused).to eq("“lamp”, 2 comments")
      expect(lit).to eq([ "lamp" ])
    end

    it "closes the box when someone tabs out of it" do
      tab_to "“gull”, 1 comment"
      press :enter
      expect(box).to have_field("comment[body]")
      tab_to "Comment"
      press :tab
      expect(page).to have_no_css("[role=dialog]")
      expect(focused).to eq("←\u00A01. The Letter")
    end

    it "keeps the keyboard in the box after voting, editing, commenting and deleting" do
      tab_to "“lamp”, 2 comments"
      press :enter
      tab_to "Agree"
      press :enter
      expect(box).to have_css("button[aria-pressed=true]:focus", text: "Agree")

      page.driver.browser.action.key_down(:shift).send_keys(:tab).key_up(:shift).perform until focused == "Edit"
      press :enter
      expect(box).to have_css("li textarea:focus")
      press "?"
      press :tab
      press :enter
      expect(box).to have_css("summary:focus", text: "Edit")
      expect(box).to have_text("?Why twice?")

      tab_to "Delete"
      accept_confirm { press :enter }
      expect(box).to have_css("li:focus", text: "This comment was deleted by the commenter.")

      box.find_field("comment[body]").send_keys("Fine")
      press :tab
      press :enter
      expect(box).to have_css("li", text: "Fine")
      expect(box).to have_css("#comment_form textarea:focus")
      expect(said).to eq("New comment from Quiet Heron")
    end

    it "says why a comment was refused, and stays in the field" do
      tab_to "“gull”, 1 comment"
      press :enter
      box.find_field("comment[body]").send_keys(" ")
      press :tab
      press :enter
      expect(box).to have_css("[role=alert]", text: "Body can't be blank")
      expect(box).to have_css("#comment_form textarea[aria-describedby=comment_error]:focus")
    end

    it "goes to the text when the passage's last comment is deleted" do
      Comment.where(readership: nil).destroy_all
      visit current_path
      tab_to "“lamp”, 1 comment"
      press :enter
      tab_to "Delete"
      accept_confirm { press :enter }
      expect(page).to have_no_css("[role=dialog]")
      expect(page).to have_css("article:focus")
      expect(page).to have_no_button("“lamp”, 1 comment")
    end
  end

  describe "choosing words" do
    before { open_as users(:two) }

    it "moves by word and by line, takes in more with Shift, and comments on them with Enter" do
      expect(page).to have_no_text("Arrow keys choose words.")
      tab_to "Chapter text"
      expect(page).to have_text("Arrow keys choose words.")
      press :arrow_right
      expect(chosen).to eq("The")
      press :arrow_right
      expect([ chosen, said ]).to eq([ "lamp", "lamp" ])
      press_with_shift :arrow_right
      press_with_shift :arrow_right
      expect([ chosen, said ]).to eq([ "lamp had gone", "3 words, from lamp to gone" ])
      press_with_shift :arrow_left
      expect(chosen).to eq("lamp had")
      sleep 0.4
      expect(page).to have_no_css("[role=dialog]")

      press :enter
      expect(box).to have_css("textarea:focus")
      expect(page).to have_no_text("Arrow keys choose words.")
      press "Why that lamp?"
      press :tab
      press :enter
      expect(box).to have_css("li", text: "Why that lamp?")
      expect(chapter.text[Comment.last.start_offset...Comment.last.end_offset]).to eq("lamp had")

      # Back where they were.
      press :escape
      expect(page).to have_css("article:focus")
      expect(chosen).to eq("lamp had")
      expect(page).to have_button("“lamp had”, 1 comment", visible: :all)
    end

    it "takes a word that's partly in italics whole, and goes up and down by line" do
      tab_to "Chapter text"
      press :arrow_right
      press :arrow_down
      expect(chosen).to eq("She")
      2.times { press :arrow_right }
      expect(chosen).to eq("relight")
      press :arrow_up
      expect(chosen).to eq("lamp").or eq("had")
      press :arrow_up
      expect(chosen).to eq("lamp").or eq("had")
      expect { 30.times { press :arrow_down } }.to change { scroll_position }
      expect(chosen).to eq("Rain").or eq("fell")
    end

    it "leaves the arrow keys alone for someone who clicked the text" do
      find("article p", text: "She didn't").click
      press :arrow_down
      expect(chosen).to eq("")
      expect(page).to have_no_css("[data-choosing]")
    end
  end
end
