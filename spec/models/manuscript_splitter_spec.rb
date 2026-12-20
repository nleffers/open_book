require "rails_helper"

RSpec.describe ManuscriptSplitter do
  def split(html, **) = described_class.new(html, **)
  def text(html, **) = split(PlainText.to_html(html), **)
  def titles(splitter) = splitter.chapters.map(&:title)
  def front(splitter) = splitter.front.map { |node| node.text.squish }

  describe "choosing how to split" do
    it "uses the headings the contents page links to first" do
      splitter = split(<<~HTML)
        <p><a href="#a">The Storm</a></p><p><a href="#b">The Calm</a></p>
        <h1>Chapter 1</h1><h2 id="a">The Storm</h2><p>One.</p><h1>Chapter 2</h1><h2 id="b">The Calm</h2><p>Two.</p>
      HTML
      expect(splitter.way).to eq("h2")
      expect(splitter).to be_left_out_contents
    end

    it "then uses headings that are called chapters, not the parts above them" do
      splitter = split("<h1>Part One</h1><h2>Chapter 1</h2><p>One.</p><h1>Part Two</h1><p>Later.</p><h2>Chapter 2</h2><p>Two.</p>")
      expect(titles(splitter)).to eq([ "Chapter 1", "Chapter 2" ])
      expect(splitter.chapters.map { |chapter| splitter.html_for(chapter) }).to eq([ "<h1>Part One</h1><p>One.</p>", "<h1>Part Two</h1><p>Later.</p><p>Two.</p>" ])
    end

    it "then uses the biggest heading there's more than one of, with a lone title in front" do
      splitter = split("<h1>My Novel</h1><p>By me</p><h2>The Storm</h2><p>One.</p><h3>Later</h3><p>Two.</p><h2>The Calm</h2>")
      expect(titles(splitter)).to eq([ "The Storm", "The Calm" ])
      expect(front(splitter)).to eq([ "My Novel", "By me" ])
      expect(splitter.ways).to eq("h1" => 1, "h2" => 2, "h3" => 1, "whole" => 1)
    end

    it "then uses typed lines, even under a lone heading" do
      expect(titles(split("<h1>My Novel</h1><p>Chapter 1</p><p>One.</p><p>Chapter 2</p><p>Two.</p>"))).to eq([ "Chapter 1", "Chapter 2" ])
    end

    it "then uses a lone heading, and otherwise keeps the file whole" do
      expect(titles(split("<h1>The Storm</h1><p>One.</p>"))).to eq([ "The Storm" ])
      expect(titles(split("<p>One.</p>"))).to eq([ nil ])
    end

    it "uses the writer's choice if it's possible" do
      html = "<h1>One</h1><p>Text.</p><h1>Two</h1><h2>Scene</h2>"
      expect(split(html, way: "h2").way).to eq("h2")
      expect(split(html, way: "h4").way).to eq("h1")
    end

    it "doesn't offer a way that finds too many to be chapters" do
      stub_const("#{described_class}::MOST_CHAPTERS", 2)
      expect(split("<h1>A</h1><h1>B</h1><h1>C</h1>").ways.keys).to eq([ "whole" ])
      expect(text("Chapter 1\n\nChapter 2\n\nChapter 3").ways.keys).to eq([ "whole" ])
    end
  end

  describe "typed chapter lines" do
    it "recognizes them" do
      [ "Chapter 1", "CHAPTER IV", "Chapter Twenty-One", "Chapter One: The Storm", "CHAPTER 3. The Spouter-Inn.", "Chapter 2 The Mail", "Chapter 5 – Home", "Epilogue", "PROLOGUE: Before" ].each do |line|
        expect(text("#{line}\n\nText.").ways).to have_key("lines"), line
      end
    end

    it "isn't fooled by sentences" do
      [ "Chapter one was the hardest to write.", "The last chapter 1", "Introduction to the sea", "Chapters 1", "Chapter 1: #{"long " * 30}" ].each do |line|
        expect(text("#{line}\n\nText.").ways.keys).to eq([ "whole" ]), line
      end
    end

    it "allows a title on the line below" do
      expect(titles(text("CHAPTER I.\nDown the Rabbit-Hole\n\nText."))).to eq([ "CHAPTER I. Down the Rabbit-Hole" ])
    end

    it "finds them in a file with no blank lines" do
      splitter = text("My Novel\nChapter 1\nOne.\nMore.\nChapter 2\nTwo.")
      expect(titles(splitter)).to eq([ "Chapter 1", "Chapter 2" ])
      expect(front(splitter)).to eq([ "My Novel" ])
      expect(splitter.chapters.map(&:word_count)).to eq([ 2, 1 ])
    end
  end

  describe "a contents page" do
    it "is left out when it's a list of links, along with its title" do
      splitter = split('<h1>Contents</h1><ul><li><a href="#a">One</a></li><li><a href="#b">Two</a></li></ul><h1 id="a">One</h1><h1 id="b">Two</h1>')
      expect(titles(splitter)).to eq([ "One", "Two" ])
      expect(splitter.front).to be_empty
    end

    it "is left out when it's typed, keeping what comes between it and the first chapter" do
      splitter = text("Contents\n\nChapter 1. The Storm\n\nChapter 2. The Calm\n\nFor my sister.\n\nChapter 1\n\nOne.\n\nChapter 2\n\nTwo.")
      expect(titles(splitter)).to eq([ "Chapter 1", "Chapter 2" ])
      expect(front(splitter)).to eq([ "For my sister." ])
      expect(splitter).to be_left_out_contents
    end

    it "isn't mistaken for a second part that starts again at chapter 1" do
      long = "word " * 30
      splitter = text([ 1, 2, 1, 2 ].map { |number| "Chapter #{number}\n\n#{long}" }.join("\n\n"))
      expect(titles(splitter)).to eq([ "Chapter 1", "Chapter 2", "Chapter 1", "Chapter 2" ])
      expect(splitter).not_to be_left_out_contents
    end
  end

  it "ignores blank headings, and keeps ones with no text" do
    splitter = split("<h1>One</h1><h1> </h1><h1><br></h1><p>Text.</p><h1>Two</h1><h1>Three</h1>")
    expect(splitter.chapters.map { |chapter| [ chapter.title, chapter.word_count ] }).to eq([ [ "One", 1 ], [ "Two", 0 ], [ "Three", 0 ] ])
  end

  it "treats a very long heading as text" do
    expect(titles(split("<h1>One</h1><h1>#{"long " * 50}</h1><h1>Two</h1>"))).to eq([ "One", "Two" ])
  end

  it "keeps scene breaks, and text that isn't in a paragraph" do
    splitter = split("<h1>One</h1>Loose <em>text</em><hr><p>After.</p>")
    expect(splitter.html_for(splitter.chapters.first)).to eq("Loose <em>text</em><hr><p>After.</p>")
  end

  it "loses no text, however it's split" do
    html = "Loose<h1>Title</h1><p>Part</p><h2>Chapter 1</h2><p>a<br>b<br>Chapter 2<br>c</p><h1>Part Two</h1><p>d</p><h2>Two</h2><h3>e</h3><h1>Part Three</h1>"
    words = ->(nodes) { nodes.flat_map { |node| node.text.split }.join.chars.sort }
    everything = words.call(Nokogiri::HTML5.fragment(html).children)

    split(html).ways.each_key do |way|
      splitter = split(html, way:)
      [ splitter.chapters.each_index.to_a, [ splitter.chapters.size - 1 ], [] ].each do |kept|
        front, chapters = splitter.keep(kept)
        expect(words.call(front + chapters.flat_map(&:nodes_with_heading))).to eq(everything), way
      end
    end
  end

  describe "footnotes" do
    let(:html) do
      markdown = "# One[^1]\n\nThe lamp[^2] went out.\n\n# Two\n\nNo notes.\n\n# Three\n\nShe climbed.[^3]\n\n[^1]: On the title.\n[^2]: An oil lamp.\n[^3]: Slowly."
      ManuscriptHtml.sanitize(Pandoc.to_html(markdown, from: "commonmark+footnotes"), keep_links: true)
    end
    let(:splitter) { split(html) }
    let(:chapters) { splitter.chapters.map { |chapter| ManuscriptHtml.sanitize(splitter.html_for(chapter)) } }

    it "go into their own chapter, with the numbers they had" do
      expect(titles(splitter)).to eq([ "One", "Two", "Three" ])
      expect(chapters[0]).to include("An oil lamp.", "On the title.", '<ol start="1">')
      expect(chapters[0]).not_to include("Slowly")
      expect(chapters[1].strip).to eq("<p>No notes.</p>")
      expect(chapters[2]).to include("Slowly.", '<ol start="3">')
      expect(chapters[2]).not_to include("oil lamp")
    end

    it "have links that work both ways within the chapter" do
      chapters.each do |chapter|
        page = Nokogiri::HTML5.fragment(chapter)
        expect(page.css("a").map { |link| link["href"].delete_prefix("#") } - page.css("[id]").map { |node| node["id"] }).to be_empty
      end
    end
  end
end
