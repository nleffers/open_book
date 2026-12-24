require "rails_helper"

RSpec.describe "Reading full screen", type: :system do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }

  # Numbered, to tell where in the chapter someone is.
  def chapter(position)
    novel.drafts.first.chapters.create!(position:, title: "Part #{position}", viewable: true,
      body_html: (1..80).map { |number| "<p>Paragraph #{number}. She counted the steps again that night, with the <em>lamp</em> in one hand and the letter in the other.</p>" }.join)
  end

  before do
    chapter(3)
    chapter(4)
  end

  after do
    cdp "Emulation.clearDeviceMetricsOverride"
    cdp "Emulation.setTouchEmulationEnabled", enabled: false
  end

  def cdp(command, **options) = page.driver.browser.execute_cdp(command, **options)
  def press(*keys) = page.driver.browser.action.send_keys(*keys).perform
  def full_screen? = page.evaluate_script("!!document.fullscreenElement")
  def reader = find("dialog")
  def scroll_reader(to) = page.execute_script("document.querySelector('.reader-window').scrollTo(0, #{to})")

  def use_phone(width: 390, height: 760)
    cdp "Emulation.setTouchEmulationEnabled", enabled: true
    cdp "Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 2, mobile: true
  end

  def open_as(user, position: 3)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary")
    visit project_draft_chapter_path(novel, 1, position)
    expect(page).to have_button("Full screen")
  end

  # The first paragraph that starts in the window.
  def first_paragraph(within)
    page.evaluate_script(<<~JS)
      [ ...document.querySelectorAll("#{within} p") ]
        .find((paragraph) => { const { top, left } = paragraph.getBoundingClientRect(); return top >= 0 && left >= 0 })?.textContent.match(/\\d+/)[0]
    JS
  end

  def page_number = page.evaluate_script("(() => { const reader = document.querySelector('.reader-window'); return reader.scrollLeft / reader.clientWidth })()")

  # A finger going most of the way across.
  def swipe(from, to)
    finger = Selenium::WebDriver::Interactions.pointer(:touch, name: "finger")
    page.driver.browser.action(devices: [ finger ], duration: 150)
      .move_to_location(from, 400).pointer_down.move_to_location(to, 400).pointer_up.perform
  end

  def next_page = swipe(340, 60)
  def previous_page = swipe(60, 340)

  def expect_page(number)
    eventually { page_number == number }
  rescue Capybara::ExpectationNotMet
    expect(page_number).to eq(number)
  end

  def eventually(&) = page.document.synchronize { yield or raise Capybara::ExpectationNotMet, "never happened" }

  describe "on a computer" do
    it "fills the screen with the chapter, scrolls down, and closes at the place someone got to" do
      open_as users(:two)
      click_button "Full screen"
      expect(reader).to have_css("h1", text: "3. Part 3")
      eventually { full_screen? }
      expect(page.evaluate_script("getComputedStyle(document.querySelector('dialog')).backgroundColor")).to eq("rgb(0, 0, 0)")

      scroll_reader 3000
      paragraph = nil
      eventually { (paragraph = first_paragraph(".reader-window").to_i) > 10 }
      reader.find("[aria-label=Close]").click
      expect(page).to have_no_css("dialog")
      eventually { !full_screen? }
      eventually { (first_paragraph("article").to_i - paragraph).abs <= 1 }
    end

    it "opens at the place someone is at, and leaves the page where it was if they close it there" do
      open_as users(:two)
      page.execute_script("scrollTo(0, 3000)")
      paragraph = first_paragraph("article").to_i
      click_button "Full screen"
      eventually { full_screen? }
      expect(first_paragraph(".reader-window").to_i).to be_within(1).of(paragraph)
      press :escape
      expect(page).to have_no_css("dialog")
      eventually { !full_screen? && page.evaluate_script("scrollY") == 3000 }
    end

    it "stays open from one chapter to the next, and closes on the way anywhere else" do
      open_as users(:two)
      click_button "Full screen"
      eventually { full_screen? }
      reader.click_link "4. Part 4"
      expect(page).to have_css("dialog h1", text: "4. Part 4")
      expect(first_paragraph(".reader-window")).to eq("1")
      expect(full_screen?).to be(true)
      expect(reader).to have_no_css("a[rel=next]")
      expect(reader).to have_link("3. Part 3")

      page.go_back
      expect(page).to have_css("dialog h1", text: "3. Part 3")
      page.execute_script("Turbo.visit('/')")
      expect(page).to have_css("h1", text: "Shared with you").or have_css(".bookshelf")
      expect(page).to have_no_css("dialog")
      eventually { !full_screen? }
      visit project_draft_chapter_path(novel, 1, 3)
      expect(page).to have_no_css("dialog")
    end

    it "closes when a reader is removed" do
      open_as users(:two)
      expect(page).to have_css("turbo-cable-stream-source[channel='Turbo::StreamsChannel'][connected]", visible: :all, count: 2)
      click_button "Full screen"
      eventually { full_screen? }
      readerships(:reader).broadcast_removal
      expect(page).to have_css("[role=alert]", text: "You no longer have access to The Lighthouse.")
      expect(page).to have_no_css("dialog")
      eventually { !full_screen? }
    end

    it "closes when the browser leaves full screen by itself" do
      open_as users(:two)
      click_button "Full screen"
      eventually { full_screen? }
      page.execute_script("document.exitFullscreen()")
      expect(page).to have_no_css("dialog")
    end

    it "scrolls with the keyboard, and gives it back to the button" do
      open_as users(:two)
      page.execute_script("document.querySelector('[data-reader-target=button]').focus()")
      press :enter
      expect(page).to have_css("dialog .reader-window:focus")
      press :space
      eventually { first_paragraph(".reader-window").to_i > 1 }
      press :escape
      expect(page).to have_css("[data-reader-target=button]:focus")
    end

    it "leaves out comments, and keeps a reader's watermark and copy guard" do
      start = Chapter.find_by!(position: 3, draft: novel.drafts.first).text.index("lamp")
      Chapter.find_by!(position: 3, draft: novel.drafts.first).comments.create!(body: "Which lamp?", start_offset: start, end_offset: start + 4)
      open_as users(:two)
      click_button "Full screen"
      expect(reader).to have_no_text("Which lamp?")
      expect(reader).to have_css("text", text: "Quiet Heron", visible: :all)
      copied = page.evaluate_script("document.querySelector('.reader-window').dispatchEvent(new ClipboardEvent('copy', { bubbles: true, cancelable: true }))")
      expect(copied).to be(false)
      reader.find("em", match: :first).double_click
      sleep 0.4
      expect(page).to have_no_css("[role=dialog]")
    end

    it "has no watermark or copy guard for the writer" do
      open_as users(:one)
      click_button "Full screen"
      expect(reader).to have_no_css("pattern", visible: :all)
      copied = page.evaluate_script("document.querySelector('.reader-window').dispatchEvent(new ClipboardEvent('copy', { bubbles: true, cancelable: true }))")
      expect(copied).to be(true)
    end
  end

  describe "on a phone" do
    before { use_phone }

    it "is in pages to swipe through, with the other chapters after the last" do
      open_as users(:two)
      click_button "Full screen"
      eventually { full_screen? }
      expect_page 0
      next_page
      expect_page 1
      next_page
      expect_page 2
      previous_page
      expect_page 1

      # Every line is inside its page.
      sides = page.evaluate_script(<<~JS)
        (() => {
          const reader = document.querySelector(".reader-window")
          return [ ...reader.querySelectorAll("p, h1, a") ].flatMap((element) => [ ...element.getClientRects() ])
            .map(({ left, right }) => [ (left + reader.scrollLeft) % 390, (right + reader.scrollLeft) % 390 ]).filter(([ left, right ]) => left < 20 || right > 370 || right < left).length
        })()
      JS
      expect(sides).to eq(0)

      page.execute_script("document.querySelector('.reader-window').scrollLeft = 1e6")
      expect_page page.evaluate_script("document.querySelectorAll('.reader-page').length - 1")
      reader.click_link "4. Part 4"
      expect(page).to have_css("dialog h1", text: "4. Part 4")
      expect(page_number).to eq(0)
    end

    it "keeps someone's place when the phone is turned, and turned back" do
      open_as users(:two)
      click_button "Full screen"
      eventually { full_screen? }
      (1..3).each do |number|
        next_page
        expect_page number
      end
      paragraph = first_paragraph(".reader-window").to_i
      use_phone width: 760, height: 390
      eventually { page.evaluate_script("document.querySelector('.reader-window').clientWidth") == 760 }
      eventually { (page_number % 1).zero? && first_paragraph(".reader-window").to_i.between?(paragraph - 2, paragraph + 2) }
      use_phone
      expect_page 3
      reader.find("[aria-label=Close]").click
      eventually { first_paragraph("article").to_i.between?(paragraph - 1, paragraph + 1) }
    end
  end
end
