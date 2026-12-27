require "rails_helper"

RSpec.describe "When a comment was made", type: :system do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  # New comments reach the page through a broadcast job, so jobs run as soon as they're queued.
  around { |example| perform_enqueued_jobs { example.run } }

  let(:opening) { chapters(:opening) }

  after { browser_in "" }

  def browser_in(time_zone) = page.driver.browser.execute_cdp("Emulation.setTimezoneOverride", timezoneId: time_zone)

  def sign_in(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("header summary")
  end

  def comment(made_at, **fields)
    opening.comments.create!(readership: readerships(:reader), body: "Why twice?", start_offset: 4, end_offset: 8, created_at: made_at, updated_at: made_at, **fields)
  end

  def open_box
    page.execute_script("document.querySelector('[data-passage-target=passages] button').click()")
  end

  def tooltip = find("[role=tooltip]").text.gsub(/[[:space:]]+/, " ")

  # Every tooltip, open or not. Browsers put a narrow space before AM and PM.
  def exact_times_in(element) = element.all("[role=tooltip]", visible: :all, minimum: 1).map { |time| time.text(:all).gsub(/[[:space:]]+/, " ") }

  def times_in(element) = element.all("time", minimum: 1).map(&:text)

  def press(*keys) = page.driver.browser.action.send_keys(*keys).perform

  it "says how long ago, in the longest unit that fits" do
    [ 13.months, 1.year - 1.day, 70.days, 26.hours, 119.minutes, 1.hour, 90.seconds, 5.seconds ].each { |ago| comment ago.ago }
    sign_in users(:two)
    visit project_draft_chapter_path(projects(:novel), 1, 1)
    open_box
    expect(times_in(find("[role=dialog]"))).to eq([
      "1 year ago", "11 months ago", "2 months ago", "1 day ago", "1 hour ago", "1 hour ago", "1 minute ago", "less than a minute ago"
    ])
  end

  it "keeps up while the page is open" do
    # The page's minutes go by in a fifth of a second.
    script = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: "const every = setInterval; window.setInterval = (run, time) => every(run, time / 300)")
    comment 30.minutes.ago
    sign_in users(:two)
    visit project_draft_chapter_path(projects(:novel), 1, 1)
    open_box
    expect(find("[role=dialog]")).to have_css("time", text: "30 minutes ago")
    page.execute_script("const now = Date.now; Date.now = () => now() + 40 * 60 * 1000")
    expect(find("[role=dialog]")).to have_css("time", text: "1 hour ago")
    expect(find("[role=dialog]")).to have_css("button[aria-label^='1 hour ago, ']")
  ensure
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: script["identifier"])
  end

  describe "exactly, in a tooltip" do
    it "is in the time zone of whoever's looking, on a 12-hour clock" do
      comment Time.utc(2026, 7, 4, 23, 49)
      comment Time.utc(2026, 12, 25, 5, 5)

      browser_in "America/New_York"
      sign_in users(:two)
      visit project_draft_chapter_path(projects(:novel), 1, 1)
      open_box
      expect(exact_times_in(find("[role=dialog]"))).to eq([ "Jul 4, 2026, 7:49 PM", "Dec 25, 2026, 12:05 AM" ])

      # Already the next day there.
      browser_in "Asia/Tokyo"
      visit current_path
      open_box
      expect(exact_times_in(find("[role=dialog]"))).to eq([ "Jul 5, 2026, 8:49 AM", "Dec 25, 2026, 2:05 PM" ])
    end

    describe "opens" do
      before do
        8.times { |number| comment Time.utc(2020, 7, number + 1, 23, 49) }
        browser_in "America/New_York"
        sign_in users(:two)
        visit project_draft_chapter_path(projects(:novel), 1, 1)
        open_box
        expect(page).to have_no_css("[role=tooltip]")
      end

      def last_time = all("[role=dialog] [data-controller=time-ago] button", minimum: 8).last
      def first_time = all("[role=dialog] [data-controller=time-ago] button", minimum: 8).first

      it "from hovering, and stays while the pointer is on it" do
        last_time.hover
        expect(tooltip).to eq("Jul 8, 2020, 7:49 PM")
        find("[role=tooltip]").hover
        expect(tooltip).to eq("Jul 8, 2020, 7:49 PM")
        find("[role=dialog] textarea").hover
        expect(page).to have_no_css("[role=tooltip]")
        expect(page).to have_css("[role=dialog]")
      end

      it "from the keyboard, and Escape closes it before the comments" do
        press :tab
        expect(page).to have_css("[role=dialog] ol:focus")
        press :tab
        expect(tooltip).to eq("Jul 1, 2020, 7:49 PM")
        # The list scrolled up to it, and the tooltip went along.
        apart = page.evaluate_script(<<~JS)
          (() => {
            const tooltip = document.querySelector("[role=tooltip]:not([hidden])").getBoundingClientRect()
            const button = document.activeElement.getBoundingClientRect()
            return Math.max(Math.abs(tooltip.left - button.right), Math.abs(tooltip.top + tooltip.bottom - button.top - button.bottom))
          })()
        JS
        expect(apart).to be < 1
        press :escape
        expect(page).to have_no_css("[role=tooltip]")
        expect(page).to have_css("[role=dialog]")
        press :escape
        expect(page).to have_no_css("[role=dialog]")
      end

      it "from a tap, and a tap anywhere else closes it" do
        page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: true)
        tap = ->(element) { page.driver.browser.action(devices: [ Selenium::WebDriver::Interactions.pointer(:touch, name: "finger") ]).move_to(element.native).pointer_down.pointer_up.perform }
        tap.(last_time)
        expect(tooltip).to eq("Jul 8, 2020, 7:49 PM")
        tap.(find("[role=dialog] textarea"))
        expect(page).to have_no_css("[role=tooltip]")
      ensure
        page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: false)
      end
    end
  end

  it "is on comments that arrive live, and stays the same when they're edited or deleted" do
    first = comment(Time.utc(2020, 7, 4, 23, 49))
    browser_in "America/New_York"
    sign_in users(:one)
    visit project_draft_chapter_path(projects(:novel), 1, 1)
    expect(page).to have_no_css("turbo-cable-stream-source:not([connected])", visible: :all)
    open_box

    second = comment(Time.utc(2020, 7, 5, 16, 0), body: "And again")
    box = find("[role=dialog]")
    expect(box).to have_text("And again")
    times = [ "Jul 4, 2020, 7:49 PM", "Jul 5, 2020, 12:00 PM" ]
    expect(exact_times_in(box)).to eq(times)

    first.update!(body: "Why three times?")
    second.remove!
    expect(box).to have_text("(edited)").and have_text("This comment was deleted by the commenter.")
    expect(exact_times_in(box)).to eq(times)
  end

  it "is on Open Mic and support's pages too" do
    comment 3.hours.ago
    posting = Posting.create!(chapter: opening)
    sign_in users(:four)
    visit posting_path(posting)
    open_box
    expect(times_in(find("[role=dialog]"))).to eq([ "3 hours ago" ])

    users(:one).access_requests.create!(support_user: users(:support)).allow!
    find("header summary").click
    click_button "Sign out"
    expect(page).to have_css("h1", text: "Sign in")
    sign_in users(:support)
    users(:support).sessions.last.touch(:second_step_at)
    visit support_user_project_draft_chapter_path(users(:one), projects(:novel), 1, 1)
    expect(times_in(find("#comments"))).to eq([ "3 hours ago" ])
    find("#comments time").hover
    expect(page).to have_css("[role=tooltip]")
  end
end
