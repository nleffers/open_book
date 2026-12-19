require "rails_helper"

RSpec.describe PlainText do
  it "turns blank lines into paragraphs and single line breaks into <br>" do
    expect(described_class.to_html("One\r\n\r\nTwo\r\nThree")).to eq("<p>One</p>\n\n<p>Two\n<br />Three</p>")
  end

  it "shows everything as it was typed" do
    html = described_class.to_html("    Two *stars* & a <script>alert(1)</script>")
    expect(html).to eq("<p>    Two *stars* &amp; a &lt;script&gt;alert(1)&lt;/script&gt;</p>")
  end

  it "reads UTF-8, with or without a byte order mark, and Windows-1252" do
    expect(described_class.to_html("\uFEFF“café”".b)).to eq("<p>“café”</p>")
    expect(described_class.to_html("“café”".encode("Windows-1252").b)).to eq("<p>“café”</p>")
  end
end
