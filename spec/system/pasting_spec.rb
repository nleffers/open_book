require "rails_helper"

RSpec.describe "Pasting a draft", type: :system do
  fixtures :users, :series, :projects

  let(:novel) { projects(:novel) }
  let(:box) { find("[role=textbox]") }

  before do
    visit new_session_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "plum-harbour-kettle-8317"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "My projects").or have_css(".bookshelf")
    visit new_project_draft_path(novel)
  end

  # What copying puts on the clipboard, without using the computer's own.
  def paste(html: nil, text: "")
    box.click
    execute_script(<<~JS, box, html, text)
      const [ box, html, text ] = arguments
      const clipboardData = new DataTransfer()
      if (html) clipboardData.setData("text/html", html)
      clipboardData.setData("text/plain", text)
      box.dispatchEvent(new ClipboardEvent("paste", { clipboardData, bubbles: true, cancelable: true }))
    JS
  end

  def in_the_box = evaluate_script("arguments[0].innerHTML", box)

  def save(form: "Novel or other book")
    select form, from: "What are you pasting?"
    click_button "Save as a new draft"
    expect(page).to have_text("saved. Readers can't see them")
    novel.drafts.last.chapters.map(&:body_html)
  end

  # Made by textutil, which writes HTML the way Apple's own apps do.
  it "keeps the formatting from Apple's apps" do
    paste html: file_fixture("copied_from_apple.html").read
    html = '<p class="text-center"><strong>The Rain</strong></p><p><br></p>' \
      "<p>It <em>rained</em> and <u>nobody</u> was <s>surprised</s> at noon, x<sup>2</sup>.</p>" \
      '<p class="text-center">* * *</p><p class="text-right">Yours, <strong><em>M.</em></strong></p><p>Last line.</p>'
    expect(in_the_box).to eq(html)
    expect(save).to eq([ html ])

    click_link "Chapter 1"
    expect(find("article p", text: "* * *").style("text-align")).to eq("text-align" => "center")
    expect(find("article p", text: "Yours").style("text-align")).to eq("text-align" => "right")
  end

  it "keeps the formatting from Google Docs, which isn't all bold" do
    paste html: <<~HTML.delete("\n")
      <meta charset="utf-8"><b style="font-weight:normal;" id="docs-internal-guid-1"><h1 dir="ltr"><span style="font-weight:400">Chapter 1</span></h1>
      <p dir="ltr" style="text-align:center"><span style="font-style:italic;color:#000000">Rain</span><span> fell. </span><span style="font-weight:700">Hard.</span></p>
      <br><p><a href="https://example.com" style="text-decoration:none"><span style="text-decoration:underline">A link</span></a></p></b><br class="Apple-interchange-newline">
    HTML
    expect(save).to eq([ '<p class="text-center"><em>Rain</em> fell. <strong>Hard.</strong></p><p><br></p><p>A link</p>' ])
  end

  it "keeps small capitals, lists, quotes and dividers, and the spaces around formatting" do
    paste html: <<~HTML.delete("\n")
      <div><p class=MsoNormal align=center style='mso-pagination:none'><span style='font-variant:small-caps'>Noon</span></p><p>&nbsp;</p></div>
      <div>and <strike>stayed</strike> <font color="red">out</font></div><blockquote>A letter.</blockquote><ul><li>One</li></ul><hr><h2>Later</h2>
    HTML
    expect(in_the_box).to eq('<p class="text-center"><span class="smallcaps">Noon</span></p><p><br></p>' \
      "<p>and <s>stayed</s> out</p><blockquote>A letter.</blockquote><ul><li>One</li></ul><hr><h2>Later</h2>")
  end

  it "makes a paragraph of each line of plain text" do
    paste text: "Chapter 1\r\nIt <b>rained</b>.\n\nShe left.\nChapter 2\nThe end."
    expect(save).to eq([ "<p>It &lt;b&gt;rained&lt;/b&gt;.</p><p><br></p><p>She left.</p>", "<p>The end.</p>" ])
  end

  it "leaves out scripts and pictures" do
    paste html: %(<p>Hi <img src=x onerror="document.title = 'bad'"><script>document.title = "bad"</script>there</p>)
    expect(in_the_box).to eq("<p>Hi there</p>")
    expect(page).to have_title("Paste a draft")
  end

  it "can be typed in too, with a new paragraph for each line" do
    box.click
    box.send_keys("It rained.", :enter, "She left.")
    expect(save).to eq([ "<p>It rained.</p><p>She left.</p>" ])
  end

  it "goes where the cursor is, and can be undone" do
    paste html: "<p>One.</p><p>Three.</p>"
    paste html: "<p>Four.</p>"
    expect(box).to have_text("Four.")
    execute_script("document.execCommand('undo')")
    expect(box).to have_no_text("Four.")
    expect(box).to have_text("Three.")
  end
end
