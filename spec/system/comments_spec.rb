require "rails_helper"

RSpec.describe "Commenting on a passage", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # New comments reach the page through a broadcast job, so jobs run as soon as they're queued.
  around { |example| perform_enqueued_jobs { example.run } }

  let(:novel) { projects(:novel) }
  # The opening chapter's text is "The lamp had gone out twice that week."
  let(:opening) { chapters(:opening) }

  def sign_in_as(user)
    visit new_session_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary", text: user.name)
  end

  def open(chapter)
    visit project_draft_chapter_path(novel, chapter.draft.number, chapter.position)
  end

  def comment_on(from, to, body, readership: readerships(:reader))
    opening.comments.create!(readership:, body:, start_offset: from, end_offset: to)
  end

  # A comment's text: who made it, when, and what it says. In the hidden list, it has the tooltip's exact time too.
  def comment_by(name, body) = /#{Regexp.escape(name).gsub("\\ ", "\\s+")}\s+less than a minute ago\s.*#{Regexp.escape(body)}/m

  # Finds some text in the chapter, as a range. Shared by the helpers below.
  FIND_TEXT = <<~JS.freeze
    const findText = (from, to) => {
      const walker = document.createTreeWalker(document.querySelector("article"), NodeFilter.SHOW_TEXT)
      let start, end
      for (let node = walker.nextNode(); node; node = walker.nextNode()) {
        if (!start && node.data.includes(from)) start = [ node, node.data.indexOf(from) ]
        if (start && node.data.includes(to)) end = [ node, node.data.indexOf(to) + to.length ]
      }
      const range = document.createRange()
      range.setStart(...start)
      range.setEnd(...end)
      return range
    }
  JS

  # Selects from the start of one piece of text to the end of another, the way dragging would. Returns the words selected.
  def select_text(from, to = from)
    page.evaluate_script(<<~JS, from, to)
      ((from, to) => {
        #{FIND_TEXT}
        const range = findText(from, to)
        getSelection().removeAllRanges()
        getSelection().addRange(range)
        return range.toString()
      })(arguments[0], arguments[1])
    JS
  end

  # Moves the pointer over the middle of some text. Selenium's own hover isn't reliable in headless Chrome.
  def hover_over(text)
    page.execute_script(<<~JS, text)
      ((text) => {
        #{FIND_TEXT}
        const rect = findText(text, text).getClientRects()[0]
        const at = { clientX: rect.left + rect.width / 2, clientY: rect.top + rect.height / 2, bubbles: true }
        document.querySelector("article").dispatchEvent(new MouseEvent("mousemove", at))
      })(arguments[0])
    JS
  end

  # Moves the pointer onto the chapter, but off every passage.
  def move_off_passages
    page.execute_script(<<~JS)
      const article = document.querySelector("article").getBoundingClientRect()
      document.querySelector("article").dispatchEvent(new MouseEvent("mousemove", { clientX: article.right - 1, clientY: article.bottom - 1, bubbles: true }))
    JS
  end

  def box = find("[role=dialog]", visible: :all)

  # These wait, because the box opens just after a selection stops and closes just after the pointer leaves.
  def have_box_open = have_css("[role=dialog]")
  def have_box_closed = have_no_css("[role=dialog]")

  # The words in each highlight layer, and in the open passage's.
  def highlights
    page.evaluate_script(<<~JS)
      Object.fromEntries([ "comment-1", "comment-2", "comment-3", "comment-active" ]
        .map((name) => [ name, Array.from(CSS.highlights.get(name) || [], (range) => range.toString()) ]))
    JS
  end

  it "opens an empty box with just the comment field for new text, and saves where the passage is" do
    sign_in_as users(:two)
    open opening
    expect(page).to have_box_closed

    select_text "lamp"
    expect(page).to have_box_open
    expect(box).to have_field("comment[body]")
    expect(box).to have_no_css("li")
    expect(box).to have_no_text("Too many")
    expect(page).to have_field("comment[start_offset]", type: :hidden, with: "4")
    expect(page).to have_field("comment[end_offset]", type: :hidden, with: "8")
    expect(highlights["comment-active"]).to eq([ "lamp" ])

    fill_in "comment[body]", with: "Why twice?"
    click_on "Comment"
    expect(box).to have_css("li", text: "Why twice?")
    expect(box).to have_field("comment[body]", with: "")
    expect(Comment.last).to have_attributes(start_offset: 4, end_offset: 8, readership: readerships(:reader))
    expect(highlights["comment-1"]).to eq([ "lamp" ])

    fill_in "comment[body]", with: "And why that week?"
    click_on "Comment"
    expect(box).to have_css("li", count: 2)
    expect(Comment.last).to have_attributes(start_offset: 4, end_offset: 8, body: "And why that week?")
  end

  it "keeps what someone typed when they're posting too fast, so they can send it again" do
    sign_in_as users(:two)
    open opening
    allow(CommentsController.cache_store).to receive(:increment).and_return(21, 1)
    select_text "lamp"
    fill_in "comment[body]", with: "Why twice?"
    click_on "Comment"
    expect(box).to have_css("[role=alert]", text: "Try again in a few minutes.")
    expect(box).to have_field("comment[body]", with: "Why twice?")

    click_on "Comment"
    expect(box).to have_css("li", text: "Why twice?")
    expect(box).to have_no_css("[role=alert]").and have_field("comment[body]", with: "")
    expect(Comment.sole).to have_attributes(start_offset: 4, end_offset: 8)
  end

  it "finds the same words again across paragraphs and formatting" do
    chapter = drafts(:first).chapters.create!(position: 3, viewable: true, title: "Third",
      body_html: "<p>The <em>keeper</em> climbed.</p>\n<p>At the top, <strong>the light</strong> was out.</p>")
    sign_in_as users(:two)
    open chapter
    selected = select_text("keeper", "light")
    expect(selected).to start_with("keeper").and end_with("the light")

    fill_in "comment[body]", with: "Long climb"
    click_on "Comment"
    expect(box).to have_css("li", text: "Long climb")
    expect(highlights["comment-1"]).to eq([ selected ])
  end

  it "has the same text as Chapter#text, whatever a chapter's formatting, so support sees the right passage" do
    chapter = drafts(:first).chapters.create!(position: 3, viewable: true, title: "Third", body_html: <<~HTML)
      <h2>Salt &amp; oil</h2><p>The&nbsp;<em>keeper</em><sup><a href="#fn1" id="fnref1">1</a></sup> climbed.<br>“Up.”</p>
      <blockquote><p>One</p><ul><li>two <strong>three</strong></li></ul></blockquote><pre>
      kept   spaces</pre><table><tr><td>a</td><td>b</td></tr></table><hr><p>Un<b>closed<p>end
    HTML
    sign_in_as users(:two)
    open chapter
    expect(page.evaluate_script("document.querySelector('article').textContent").strip).to eq(chapter.text.strip)
  end

  it "shows a new comment to everyone on the chapter without reloading, with the right name for each" do
    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      open opening
    end

    sign_in_as users(:two)
    open opening
    select_text "lamp"
    fill_in "comment[body]", with: "Why twice?"
    click_on "Comment"
    expect(box).to have_css("li", text: "Why twice?")

    Capybara.using_session(:writer) do
      expect(page).to have_css("#comments li", visible: :all, text: comment_by("Quiet Heron (two@example.com)", "Why twice?"))
      hover_over "lamp"
      expect(box).to have_text("Why twice?")
      expect(highlights["comment-active"]).to eq([ "lamp" ])
    end
  end

  it "adds a reply to a passage's box while someone else has it open, as Author or under the reader's pseudonym" do
    comment_on 4, 8, "Why twice?"

    sign_in_as users(:two)
    open opening
    select_text "lamp"
    expect(box).to have_css("li", count: 1)

    Capybara.using_session(:writer) do
      sign_in_as users(:one)
      open opening
      select_text "lamp"
      fill_in "comment[body]", with: "Wait and see"
      click_on "Comment"
      expect(box).to have_css("li", count: 2)
    end

    expect(box).to have_css("li", count: 2)
    fill_in "comment[body]", with: "Fair enough"
    click_on "Comment"
    expect(box).to have_css("li", count: 3)
    expect(box.all("li").map(&:text)).to match([ comment_by("Quiet Heron", "Why twice?"), comment_by("Author", "Wait and see"), comment_by("Quiet Heron", "Fair enough") ])

    Capybara.using_session(:writer) do
      expect(box).to have_css("li", count: 3)
      expect(box.all("li").last.text).to match(comment_by("Quiet Heron (two@example.com)", "Fair enough"))
    end
  end

  describe "hovering" do
    before do
      comment_on 4, 8, "Why twice?"
      comment_on 4, 8, "Wait and see", readership: nil
    end

    it "keeps comments hidden until then, and shows a passage's comments oldest first, with the field at the bottom" do
      sign_in_as users(:two)
      open opening
      expect(page).to have_no_text("Why twice?")

      hover_over "lamp"
      expect(page).to have_box_open
      expect(box.all("li").map(&:text)).to match([ comment_by("Quiet Heron", "Why twice?"), comment_by("Author", "Wait and see") ])
      expect(box).to have_no_text("two@example.com")
      expect(box).to have_field("comment[body]")
      expect(highlights["comment-active"]).to eq([ "lamp" ])
    end

    it "shows the writer who wrote each comment" do
      sign_in_as users(:one)
      open opening
      hover_over "lamp"
      expect(box).to have_text(/Quiet Heron\s+\(two@example\.com\)/)
    end

    it "doesn't close the box straight away when the pointer leaves, so it can get to the box" do
      sign_in_as users(:two)
      open opening
      hover_over "lamp"
      move_off_passages
      page.execute_script(%(document.querySelector("[role=dialog]").dispatchEvent(new MouseEvent("mouseenter"))))
      sleep 0.5
      expect(box).to be_visible

      page.execute_script(%(document.querySelector("[role=dialog]").dispatchEvent(new MouseEvent("mouseleave"))))
      expect(page).to have_box_closed
      expect(highlights["comment-active"]).to be_empty
    end

    it "closes with Escape" do
      sign_in_as users(:two)
      open opening
      hover_over "lamp"
      expect(page).to have_box_open
      find("body").send_keys(:escape)
      expect(page).to have_box_closed
    end

    it "opens the same box when the same words are selected again" do
      sign_in_as users(:two)
      open opening
      select_text "lamp"
      expect(box).to have_css("li", count: 2)
      expect(box).to have_field("comment[body]")
    end
  end

  describe "where the box opens" do
    let(:long) { opening.draft.chapters.create!(position: 3, body_html: "<p>Rain.</p>" * 40 + "<p>The gull waited.</p>" + "<p>Rain.</p>" * 40, viewable: true) }

    before do
      start = long.text.index("gull")
      long.comments.create!(readership: nil, body: "Which gull?", start_offset: start, end_offset: start + 4)
      sign_in_as users(:two)
      open long
      expect(page).to have_css("article")
    end

    # Scrolls so the passage is this far down the window, opens its box, and returns the top and bottom of each.
    def box_and_passage(down:)
      page.execute_script(<<~JS, down)
        ((down) => {
          #{FIND_TEXT}
          scrollBy({ top: findText("gull", "gull").getBoundingClientRect().top - innerHeight * down, behavior: "instant" })
        })(arguments[0])
      JS
      hover_over "gull"
      expect(page).to have_box_open
      page.evaluate_script(<<~JS)
        (() => {
          #{FIND_TEXT}
          return [ document.querySelector("[role=dialog]"), findText("gull", "gull") ].map((it) => it.getBoundingClientRect()).map(({ top, bottom }) => ({ top, bottom }))
        })()
      JS
    end

    it "opens below a passage near the top of the window" do
      box, passage = box_and_passage(down: 0.1)
      expect(box["top"]).to be_within(1).of(passage["bottom"] + 4)
    end

    it "opens above a passage near the bottom of the window, and grows upwards when a comment arrives" do
      box, passage = box_and_passage(down: 0.9)
      expect(box["bottom"]).to be_within(1).of(passage["top"] - 4)

      comment = long.comments.first
      long.comments.create!(readership: nil, body: "The one on the lamp", start_offset: comment.start_offset, end_offset: comment.end_offset)
      expect(self.box).to have_text("The one on the lamp")
      taller, passage = box_and_passage(down: 0.9)
      expect(taller["bottom"]).to be_within(1).of(passage["top"] - 4)
      expect(taller["top"]).to be < box["top"]
    end
  end

  describe "agreeing and disagreeing" do
    before { comment_on 4, 8, "Wait and see", readership: nil }

    def pressed = box.all("button[aria-pressed=true]").map(&:text)

    it "lets a reader agree, change their mind and take it back, and the writer's open box shows it live" do
      Capybara.using_session(:writer) do
        sign_in_as users(:one)
        open opening
        select_text "lamp"
        expect(box).to have_text("Wait and see")
        expect(box).to have_no_button("Agree")
      end

      sign_in_as users(:two)
      open opening
      select_text "lamp"
      box.click_on "Agree"
      expect(box).to have_css("button[aria-pressed=true]", text: "Agree")
      expect(page).to have_box_open
      Capybara.using_session(:writer) { expect(box).to have_text(/1 agree:\s+Quiet Heron \(two@example\.com\)/) }

      box.click_on "Disagree"
      expect(box).to have_css("button[aria-pressed=true]", text: "Disagree")
      expect(pressed).to eq([ "Disagree" ])
      Capybara.using_session(:writer) do
        expect(box).to have_text(/1 disagree:\s+Quiet Heron/)
        expect(box).to have_no_text("1 agree")
      end
      expect(page.html).not_to include("1 disagree")

      open opening
      select_text "lamp"
      expect(box).to have_css("button[aria-pressed=true]", text: "Disagree")

      box.click_on "Disagree"
      expect(box).to have_no_css("button[aria-pressed=true]")
      Capybara.using_session(:writer) { expect(box).to have_no_text("disagree") }
    end
  end

  it "doesn't offer a reader Agree or Disagree on their own comments, when the page opens or when one arrives live" do
    comment_on 4, 8, "Why twice?"
    comment_on 4, 8, "Wait and see", readership: nil
    sign_in_as users(:two)
    open opening
    select_text "lamp"
    expect(box).to have_css("li", count: 2)
    expect(box.find("li", text: "Why twice?")).to have_no_button("Agree")
    expect(box.find("li", text: "Wait and see")).to have_button("Agree")

    fill_in "comment[body]", with: "And why that week?"
    click_on "Comment"
    expect(box).to have_css("li", count: 3)
    expect(box.find("li", text: "And why that week?")).to have_no_button("Agree")
  end

  describe "editing and deleting" do
    def comment_in_box(text) = box.find("li", text:)

    it "lets a reader edit their own comment, and the writer's open box shows it live" do
      comment_on 4, 8, "Why twice?"
      comment_on 4, 8, "Wait and see", readership: nil
      Capybara.using_session(:writer) do
        sign_in_as users(:one)
        open opening
        select_text "lamp"
        expect(comment_in_box("Why twice?")).to have_no_button("Delete")
        expect(comment_in_box("Wait and see")).to have_button("Delete")
      end

      sign_in_as users(:two)
      open opening
      select_text "lamp"
      expect(comment_in_box("Wait and see")).to have_no_button("Delete")
      expect(comment_in_box("Wait and see")).to have_no_css("summary")
      comment_in_box("Why twice?").find("summary", text: "Edit").click
      expect(box).to have_no_css("p", text: "Why twice?")
      fill_in "Edit your comment", with: "Why three times?"
      click_on "Save"
      expect(comment_in_box("Why three times?")).to have_text("(edited)")
      expect(box).to have_no_field("Edit your comment")

      Capybara.using_session(:writer) do
        expect(comment_in_box("Why three times?")).to have_text("(edited)")
        expect(box).to have_no_text("Why twice?")
        expect(comment_in_box("Why three times?")).to have_no_button("Delete")
      end
    end

    it "scrolls the edit form into view, with the cursor in it" do
      3.times { comment_on 4, 8, "Wait and see", readership: nil }
      comment_on 4, 8, "Why twice?"
      sign_in_as users(:two)
      open opening
      select_text "lamp"
      box.find("summary", text: "Edit").click
      expect(box).to have_css("li textarea:focus")
      list, save = [ "[role=dialog] ol", "[role=dialog] li input[value=Save]" ].map do |css|
        page.evaluate_script("document.querySelector(arguments[0]).getBoundingClientRect().bottom", css)
      end
      expect(save).to be <= list
    end

    it "keeps the box where it is while the edit form is open" do
      comment_on 4, 8, "Why twice?"
      comment_on 24, 29, "Which week?"
      sign_in_as users(:two)
      open opening
      hover_over "lamp"
      box.find("summary", text: "Edit").click
      fill_in "Edit your comment", with: "Half written"
      hover_over "twice"
      move_off_passages
      sleep 0.5
      expect(box).to have_field("Edit your comment", with: "Half written")
    end

    it "offers Report on everyone else's comments, live ones too, and shows a moderator's deletion" do
      theirs = comment_on 4, 8, "Wait and see", readership: nil
      sign_in_as users(:two)
      open opening
      select_text "lamp"
      fill_in "comment[body]", with: "Why twice?"
      click_on "Comment"
      expect(comment_in_box("Why twice?")).to have_button("Delete")
      expect(comment_in_box("Why twice?")).to have_no_link("Report")
      expect(comment_in_box("Wait and see")).to have_link("Report")

      theirs.remove!(by_moderator: true)
      expect(comment_in_box("Author")).to have_text("This comment was deleted by a moderator.")
      expect(comment_in_box("Author")).to have_no_link("Report")

      comment_on 4, 8, "In the storm", readership: nil
      comment_in_box("In the storm").click_link("Report")
      click_button "Report"
      expect(page).to have_text("You've reported this comment.")
      click_link opening.display_title
      expect(box).to have_text("In the storm")
    end

    it "leaves a note for everyone, then nothing at all once every comment on the words is deleted" do
      comment_on 4, 8, "Why twice?"
      comment_on 4, 8, "Wait and see", readership: nil
      Capybara.using_session(:writer) do
        sign_in_as users(:one)
        open opening
        select_text "lamp"
        expect(box).to have_css("li", count: 2)
      end

      sign_in_as users(:two)
      open opening
      select_text "lamp"
      dismiss_confirm(/Delete this comment\?/) { click_button "Delete" }
      expect(box).to have_text("Why twice?")
      accept_confirm { click_button "Delete" }
      expect(comment_in_box("Quiet Heron")).to have_text("This comment was deleted by the commenter.")
      expect(comment_in_box("Quiet Heron")).to have_no_css("form")

      Capybara.using_session(:writer) do
        expect(comment_in_box("Quiet Heron")).to have_text("This comment was deleted by the commenter.")
        expect(box).to have_no_text("Why twice?")
        accept_confirm { click_button "Delete" }
        expect(page).to have_box_closed
        expect(page).to have_no_css("#comments li", visible: :all)
        expect(highlights.values).to all(be_empty)
      end

      expect(page).to have_box_closed
      expect(highlights.values).to all(be_empty)
    end

    it "keeps the box open for someone who's typing when the last comment goes" do
      comment = comment_on 4, 8, "Why twice?"
      sign_in_as users(:two)
      open opening
      select_text "lamp"
      fill_in "comment[body]", with: "Because"
      comment.remove!
      expect(box).to have_no_css("li")
      click_on "Comment"
      expect(box).to have_css("li", text: "Because")
      expect(highlights["comment-1"]).to eq([ "lamp" ])
    end
  end

  it "lets anyone comment on a chapter on Open Mic, without offering them Agree or Disagree on their own comment" do
    comment_on 4, 8, "Why twice?"
    posting = Posting.create!(chapter: opening)
    sign_in_as users(:four)
    click_on "Open Mic"
    click_on "The Lighthouse"
    expect(page).to have_current_path(posting_path(posting))

    select_text "lamp"
    expect(box.find("li", text: "Why twice?")).to have_button("Agree")
    fill_in "comment[body]", with: "Me too"
    click_on "Comment"
    expect(box).to have_css("li", count: 2)
    expect(Comment.last.readership).to have_attributes(user: users(:four), open_mic: true)
    expect(box.find("li", text: "Me too")).to have_no_button("Agree")
    expect(box.find("li", text: "Why twice?")).to have_button("Agree")
  end

  describe "overlapping passages" do
    before do
      comment_on 0, 30, "Whole sentence"
      comment_on 4, 20, "Middle"
      comment_on 9, 15, "Inner"
    end

    it "puts each in its own layer, so the overlap is darker, and hovering opens the smallest" do
      sign_in_as users(:two)
      open opening
      expect(highlights.values_at("comment-1", "comment-2", "comment-3")).to eq([ [ "The lamp had gone out twice th" ], [ "lamp had gone ou" ], [ "had go" ] ])

      hover_over "had"
      expect(box).to have_text("Inner")
      expect(box).to have_no_text("Middle")
    end

    it "explains, instead of offering the field, when a selection would make it too many" do
      sign_in_as users(:two)
      open opening
      select_text "ad g"
      expect(box).to have_text("Too many comments overlap here")
      expect(box).to have_no_field("comment[body]")
    end
  end
end
