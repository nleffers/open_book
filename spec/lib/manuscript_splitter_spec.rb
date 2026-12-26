require "rails_helper"

RSpec.describe ManuscriptSplitter do
  def split(html) = described_class.new(html).chapters.map { |chapter| [ chapter[:title], chapter[:body_html].squish ] }
  def titles(html) = split(html).map(&:first)
  def typed(text) = text.split("\n\n").map { |paragraph| "<p>#{paragraph.gsub("\n", "<br>\n")}</p>" }.join

  describe "choosing how to split" do
    it "uses the headings the contents page links to first" do
      expect(split(<<~HTML)).to eq([ [ "The Storm", "<h1>Part 1</h1><p>One.</p>" ], [ "The Calm", "<h1>Part 2</h1><p>Two.</p>" ] ])
        <p><a href="#a">The Storm</a></p><p><a href="#b">The Calm</a></p>
        <h1>Part 1</h1><h2 id="a">The Storm</h2><p>One.</p><h1>Part 2</h1><h2 id="b">The Calm</h2><p>Two.</p>
      HTML
    end

    it "then uses headings that are called chapters, not the parts above them" do
      html = "<h1>Part One</h1><h2>Chapter 1</h2><p>One.</p><h1>Part Two</h1><p>Later.</p><h2>Chapter 2</h2><p>Two.</p>"
      expect(split(html)).to eq([ [ "Chapter 1", "<h1>Part One</h1><p>One.</p>" ], [ "Chapter 2", "<h1>Part Two</h1><p>Later.</p><p>Two.</p>" ] ])
    end

    it "then uses the biggest heading there's more than one of" do
      html = "<h1>My Novel</h1><p>By me</p><h2>The Storm</h2><p>One.</p><h3>Later</h3><h2>The Calm</h2>"
      expect(split(html)).to eq([ [ "The Storm", "<h1>My Novel</h1><p>By me</p><p>One.</p><h3>Later</h3>" ], [ "The Calm", "" ] ])
    end

    it "then uses typed lines, even under a lone heading" do
      expect(titles("<h1>My Novel</h1><p>Chapter 1</p><p>One.</p><p>Chapter 2</p><p>Two.</p>")).to eq([ "Chapter 1", "Chapter 2" ])
    end

    it "then uses a lone heading, and otherwise keeps the file whole" do
      expect(split("<h1>The Storm</h1><p>One.</p>")).to eq([ [ "The Storm", "<p>One.</p>" ] ])
      expect(split("<p>One.</p><p>Two.</p>")).to eq([ [ nil, "<p>One.</p><p>Two.</p>" ] ])
    end
  end

  describe "blank lines" do
    it "keeps them inside a chapter, and not at its start or end" do
      html = "<p><br></p><p>Chapter 1</p><p><br></p><p>One.</p><p><br></p><p>Later.</p><p><br></p><p>Chapter 2</p><p>Two.</p>"
      expect(split(html)).to eq([ [ "Chapter 1", "<p>One.</p><p><br></p><p>Later.</p>" ], [ "Chapter 2", "<p>Two.</p>" ] ])
    end

    it "leaves out empty paragraphs, which don't show" do
      expect(split("<p>One.</p><p></p><p> </p><p>Two.</p>")).to eq([ [ nil, "<p>One.</p><p>Two.</p>" ] ])
    end
  end

  describe "typed chapter lines" do
    it "recognizes them" do
      [ "Chapter 1", "CHAPTER IV", "Chapter Twenty-One", "Chapter One: The Storm", "CHAPTER 3. The Spouter-Inn.", "Chapter 2 The Mail", "Chapter 5 – Home", "Epilogue", "PROLOGUE: Before" ].each do |line|
        expect(titles(typed("#{line}\n\nText."))).to eq([ line ])
      end
    end

    it "isn't fooled by sentences" do
      [ "Chapter one was the hardest to write.", "The last chapter 1", "Introduction to the sea", "Chapters 1" ].each do |line|
        expect(titles(typed("#{line}\n\nText."))).to eq([ nil ]), line
      end
    end

    it "allows a title on the line below" do
      expect(titles(typed("CHAPTER I.\nDown the Rabbit-Hole\n\nText."))).to eq([ "CHAPTER I. Down the Rabbit-Hole" ])
    end
  end

  describe "other forms" do
    def titles(text, unit) = described_class.new(typed(text), unit:).chapters.pluck(:title)

    it "split plays into acts" do
      expect(titles("ACT ONE\n\nScene 1\n\nRain.\n\nAct 2: The Storm\n\nEND OF ACT TWO", "act")).to eq([ "ACT ONE", "Act 2: The Storm" ])
      expect(titles("ACT ONE, SCENE ONE\n\nRain.\n\nACT ONE, SCENE TWO\n\nAct one was the hardest.", "act")).to eq([ "ACT ONE, SCENE ONE", "ACT ONE, SCENE TWO" ])
    end

    it "split screenplays and short stories into scenes" do
      slugs = [ "INT. LIGHTHOUSE - NIGHT", "EXT. HARBOUR", "INT./EXT. CAR - DAY", "I/E. BOAT", "12A Int. stairs - day" ]
      expect(titles(slugs.map { |slug| "#{slug}\n\nInt the dark, extra words." }.join("\n\n"), "scene")).to eq(slugs)
      expect(titles("Scene 1\n\nOne.\n\nSCENE TWO\n\nTwo.", "scene")).to eq([ "Scene 1", "SCENE TWO" ])
    end

    it "split comics into pages" do
      expect(titles("PAGE ONE (four panels)\n\nPANEL 1\n\nRain.\n\nPage 2\n\nPage 2 of the letter was missing.", "page")).to eq([ "PAGE ONE (four panels)", "Page 2" ])
    end

    it "only split poems at headings" do
      expect(titles("Chapter\n\nThe Lamp\n\nScene 1\n\nRain.", "poem")).to eq([ nil ])
      expect(described_class.new("<h1>The Lamp</h1><p>One.</p><h1>The Harbour</h1><p>Two.</p>", unit: "poem").chapters.pluck(:title)).to eq([ "The Lamp", "The Harbour" ])
      expect(titles("Interlude\n\nThe tide goes out.\n\nChapter 1\n\nIt comes back.", "poem")).to eq([ nil ])
    end

    it "aren't looked for in a book" do
      expect(titles("ACT ONE\n\nRain.\n\nINT. LIGHTHOUSE\n\nPage 1", "chapter")).to eq([ nil ])
    end
  end

  describe "a contents page" do
    it "is left out when it's a list of links, along with its title" do
      html = '<h1>Contents</h1><ul><li><a href="#a">One</a></li><li><a href="#b">Two</a></li></ul><h1 id="a">One</h1><h1 id="b">Two</h1>'
      expect(titles(html)).to eq([ "One", "Two" ])
    end
  end

  describe "what comes before chapter 1" do
    it "can be a prologue, marked with a heading or a typed line" do
      [ "<h2>Prologue</h2>", "<h1>PROLOGUE: Before</h1>", "<p>Prologue</p>" ].each do |line|
        html = "#{line}<p>Long ago.</p><h1>Part One</h1><h2>Chapter 1</h2><p>One.</p><h2>Chapter 2</h2>"
        expect(split(html)).to eq([ [ Nokogiri::HTML5.fragment(line).text, "<p>Long ago.</p>" ], [ "Chapter 1", "<h1>Part One</h1><p>One.</p>" ], [ "Chapter 2", "" ] ])
      end
    end

    it "is otherwise part of chapter 1" do
      expect(split("<p>For my sister.</p><h1>Chapter 1</h1><p>One.</p>")).to eq([ [ "Chapter 1", "<p>For my sister.</p><p>One.</p>" ] ])
    end
  end

  it "ignores blank headings, and keeps ones with no text" do
    expect(split("<h1>One</h1><h1> </h1><h1><br></h1><p>Text.</p><h1>Two</h1><h1>Three</h1>")).to eq([ [ "One", "<p>Text.</p>" ], [ "Two", "" ], [ "Three", "" ] ])
  end

  it "keeps scene breaks" do
    expect(split("<h1>One</h1><p>Before.</p><hr><p>After.</p>")).to eq([ [ "One", "<p>Before.</p><hr><p>After.</p>" ] ])
  end

  it "loses no text" do
    html = "<h1>Title</h1><p>Part</p><h2>Chapter 1</h2><p>a<br>b</p><h1>Part Two</h1><p>d</p><h2>Two</h2><h3>e</h3><h1>Part Three</h1>"
    words = ->(text) { text.gsub(/\s/, "").chars.sort }
    found = split(html).map { |title, body| "#{title}#{Nokogiri::HTML5.fragment(body).text}" }
    expect(words.call(found.join)).to eq(words.call(Nokogiri::HTML5.fragment(html).text))
  end

  describe "footnotes" do
    # In the shape Pandoc gives them.
    let(:html) do
      mark = ->(number) { %(<a href="#fn#{number}" id="fnref#{number}"><sup>#{number}</sup></a>) }
      note = ->(number, text) { %(<li id="fn#{number}"><p>#{text}<a href="#fnref#{number}">↩︎</a></p></li>) }
      <<~HTML
        <h1>One</h1><p>The#{mark.(1)} lamp#{mark.(2)} went out.</p><h1>Two</h1><p>No notes.</p><h1>Three</h1><p>She climbed.#{mark.(3)}</p>
        <section><hr><ol>#{note.(1, "The only one.")}#{note.(2, "An oil lamp.")}#{note.(3, "Slowly.")}</ol></section>
      HTML
    end

    it "go into their own chapter, with the numbers they had" do
      one, two, three = split(html)
      expect([ one, two, three ].map(&:first)).to eq([ "One", "Two", "Three" ])
      expect(one.last).to include("An oil lamp.", "The only one.", '<ol start="1">')
      expect(one.last).not_to include("Slowly")
      expect(two.last).to eq("<p>No notes.</p>")
      expect(three.last).to include("Slowly.", '<ol start="3">')
      expect(three.last).not_to include("oil lamp")
    end

    it "are found in a real Word file" do
      chapter = split(Pandoc.to_html(file_fixture("manuscript.docx").binread, from: "docx")).first
      expect(chapter.last).to include("In her own handwriting.", '<ol start="1">')
    end

    it "have links that work both ways within the chapter" do
      split(html).each do |_, body|
        page = Nokogiri::HTML5.fragment(ManuscriptHtml.sanitize(body))
        expect(page.css("a").map { |link| link["href"].delete_prefix("#") } - page.css("[id]").map { |node| node["id"] }).to be_empty
      end
    end
  end
end
