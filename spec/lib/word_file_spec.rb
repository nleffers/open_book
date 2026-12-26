require "rails_helper"

RSpec.describe WordFile do
  def html_of(text, **options) = described_class.new(word_file(text, **options)).to_html.delete("\n")

  it "keeps each paragraph's alignment and indent" do
    html = html_of("INT. LIGHTHOUSE\n\nMIRA\n\nWho's there?\n\nCUT TO:\n\nTHE END\n\nRain.", layout: [
      nil, '<w:ind w:left="2880"/>', '<w:ind w:start="1440" w:right="1440"/>', '<w:jc w:val="right"/>', '<w:jc w:val="center"/>', '<w:jc w:val="both"/>'
    ])
    expect(html).to eq('<p>INT. LIGHTHOUSE</p><p class="indented-4">MIRA</p><p class="indented-2">Who\'s there?</p>' \
      '<p class="text-right">CUT TO:</p><p class="text-center">THE END</p><p>Rain.</p>')
  end

  it "takes them from the paragraph's style, unless the paragraph has its own" do
    styles = <<~XML
      <w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:pPr><w:ind w:left="720"/></w:pPr></w:style>
      <w:style w:type="paragraph" w:styleId="Speech"><w:name w:val="Speech"/><w:basedOn w:val="Normal"/><w:pPr><w:ind w:left="1440"/></w:pPr></w:style>
      <w:style w:type="paragraph" w:styleId="Name"><w:name w:val="Name"/><w:basedOn w:val="Speech"/><w:pPr><w:jc w:val="center"/></w:pPr></w:style>
      <w:style w:type="paragraph" w:styleId="Loop"><w:name w:val="Loop"/><w:basedOn w:val="Loop"/></w:style>
    XML
    layout = [ nil, *%w[ Speech Name Loop ].map { |style| %(<w:pStyle w:val="#{style}"/>) }, '<w:pStyle w:val="Name"/><w:jc w:val="left"/>', '<w:pStyle w:val="Speech"/><w:ind w:left="0"/>' ]
    expect(html_of("A\n\nB\n\nC\n\nD\n\nE\n\nF", layout:, styles:).scan(/<p.*?>/)).to eq([
      '<p class="indented-1">', '<p class="indented-2">', '<p class="text-center">', "<p>", '<p class="indented-2">', "<p>"
    ])
  end

  it "keeps an indent of the first line, but doesn't move the first line of a hanging indent" do
    layout = [ '<w:ind w:left="720" w:hanging="720"/>', '<w:ind w:firstLine="360"/>', '<w:ind w:left="1440" w:firstLine="720"/>', '<w:ind w:firstLine="720"/><w:jc w:val="center"/>', '<w:ind w:firstLine="0"/>' ]
    expect(html_of("Barron, W.\n\nIt rained.\n\nA letter.\n\nTHE END\n\nRain.", layout:)).to eq('<p>Barron, W.</p><p class="first-line-indented">It rained.</p>' \
      '<p class="indented-2 first-line-indented">A letter.</p><p class="text-center">THE END</p><p>Rain.</p>')
  end

  it "keeps a first line's indent from the style most paragraphs use" do
    styles = '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:pPr><w:ind w:firstLine="720"/></w:pPr></w:style>'
    expect(html_of("It rained.\n\nThe lamp went out.", layout: [ '<w:ind w:firstLine="0"/>' ], styles:)).to eq('<p>It rained.</p><p class="first-line-indented">The lamp went out.</p>')
  end

  it "keeps a real Word file's words, and doesn't leave its marks in them" do
    file = file_fixture("manuscript.docx").binread
    marked, plain = [ described_class.new(file).to_html, Pandoc.to_html(file, from: "docx") ].map { |html| Nokogiri::HTML5.fragment(html).text.squish }
    expect(marked).to eq(plain)
  end

  it "converts a very big file without its layout" do
    stub_const("#{described_class}::SIZE_LIMIT", 100)
    expect(html_of("Rain.", layout: [ '<w:jc w:val="center"/>' ])).to eq("<p>Rain.</p>")
  end

  it "refuses files that aren't what they say" do
    expect { described_class.new("not a zip").to_html }.to raise_error(Pandoc::Error, /unreadable/)
  end
end
