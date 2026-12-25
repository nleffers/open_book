require "rails_helper"

RSpec.describe "Trying the demo", type: :system do
  # The seeds look for passages in the stored text. This checks the browser finds the same words.
  it "signs in as the demo writer, whose comments are highlighted on the right words" do
    load Rails.root.join("db/seeds.rb")
    visit new_session_path
    click_on "Try the demo"
    expect(page).to have_css("header summary")

    click_on "Pride and Prejudice"
    click_on "Draft 2"
    click_on "Chapter 1"
    expect(page).to have_css("h1", text: "Chapter 1")
    # The highlights appear once the page's script has started, so this waits for them.
    highlighted = page.document.synchronize do
      page.evaluate_script(<<~JS).presence or raise Capybara::ExpectationNotMet
        Array.from(CSS.highlights.get("comment-unread-1") || [], (range) => range.toString())
      JS
    end
    expect(highlighted).to contain_exactly("It is a truth universally acknowledged", "Mr. Bennet made no answer.")
  end
end
