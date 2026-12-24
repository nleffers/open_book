require "rails_helper"

RSpec.describe "The bookshelf on the home page", type: :system do
  fixtures :users, :series, :projects

  let(:harbour) { find_link("The Harbour") }
  let(:lighthouse) { find_link("The Lighthouse") }

  before do
    # Books move at once, so the pointer isn't sent to where one was halfway.
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    visit new_session_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css(".book", count: 2)
  end

  it "pulls a book out when someone points at it, and moves the next one over" do
    harbour.hover
    expect(page).to have_css(".book[data-open]", text: "The Harbour", count: 1)
    expect(page).to have_css(".book[data-moved]", text: "The Lighthouse", count: 1)

    lighthouse.hover
    expect(page).to have_css(".book[data-open]", text: "The Lighthouse", count: 1)
    expect(page).to have_no_css(".book[data-moved]")

    find("h1").hover
    expect(page).to have_no_css(".book[data-open]")
  end

  describe "with more books than fit" do
    def shelf(property) = evaluate_script("document.querySelector('.bookshelf').#{property}")

    # How far a book's front goes past either end of the part of the shelf on screen. Nothing, if all of it shows.
    def cut_off
      evaluate_script(<<~JS)
        (() => {
          const shelf = document.querySelector(".bookshelf").getBoundingClientRect()
          const book = document.querySelector(".book[data-open] a").getBoundingClientRect()
          return Math.max(0, Math.round(shelf.left - book.left), Math.round(book.right - shelf.right))
        })()
      JS
    end

    before do
      30.times { |number| users(:one).projects.create!(title: "Volume #{number + 10}") }
      visit root_path
      expect(page).to have_css(".book", count: 32)
    end

    it "scrolls sideways, on one row, without the page scrolling too" do
      expect(evaluate_script("new Set([...document.querySelectorAll('.book')].map((book) => book.offsetTop)).size")).to eq(1)
      expect(shelf("scrollWidth")).to be > shelf("clientWidth")
      expect(evaluate_script("document.documentElement.scrollWidth <= innerWidth")).to be(true)
    end

    it "opens each book in turn as the pointer moves along the shelf, and puts the last one back when it leaves" do
      left, top = evaluate_script("(({ left, top }) => [ left, top ])(document.querySelector('.book').getBoundingClientRect())")
      point_at = ->(x, y) { page.driver.browser.execute_cdp("Input.dispatchMouseEvent", type: "mouseMoved", x: left + x, y: top + y) }
      opened = ->(xs) do
        xs.map do |x|
          point_at.(x, 120)
          evaluate_script("[...document.querySelectorAll('.book')].findIndex((book) => book.hasAttribute('data-open'))")
        end.chunk_while { |a, b| a == b }.map(&:first)
      end

      # 2 pixels at a time, so it stops in the gaps too.
      expect(opened.(30.step(400, 2))).to eq([ 0, 1, 2, 3, 4 ])
      expect(opened.(400.step(30, -2))).to eq([ 4, 3, 2, 1, 0 ])

      point_at.(30, 250)
      expect(page).to have_no_css(".book[data-open]")
    end

    it "shows all of a cover at either end" do
      execute_script("document.querySelector('.book:last-child a').focus({ focusVisible: true })")
      expect(page).to have_css(".book:last-child[data-open]")
      expect(cut_off).to eq(0)

      execute_script("document.querySelector('.book:first-child a').focus({ focusVisible: true })")
      expect(page).to have_css(".book:first-child[data-open]")
      expect(cut_off).to eq(0)
    end
  end

  it "opens the book someone tabs to, even if another slides under a pointer that's resting there" do
    left, top = evaluate_script("(({ left, top }) => [ left, top ])(document.querySelector('.book').getBoundingClientRect())")
    # Where the second book goes when the first one opens.
    page.driver.browser.execute_cdp("Input.dispatchMouseEvent", type: "mouseMoved", x: left + 200, y: top + 100)
    execute_script("window.slidUnder = false; document.querySelector('.book:last-child').addEventListener('pointerenter', () => { window.slidUnder = true })")

    find_link("New project").send_keys(:tab)
    page.document.synchronize { evaluate_script("window.slidUnder") or raise Capybara::ExpectationNotMet }
    expect(page).to have_css(".book[data-open]", text: "The Harbour", count: 1)
  end

  it "pulls a book out for the keyboard, and still opens another with one click" do
    find_link("New project").send_keys(:tab)
    expect(page).to have_css(".book[data-open]", text: "The Harbour")

    lighthouse.click
    expect(page).to have_css("h1", text: "The Lighthouse")
  end
end
