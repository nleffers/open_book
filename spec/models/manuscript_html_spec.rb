require "rails_helper"

RSpec.describe ManuscriptHtml do
  def clean(html, **) = described_class.sanitize(html, **)

  # Everything in some HTML apart from its text: tags, comments, and attributes with their values.
  def parts(html)
    nodes = []
    Nokogiri::HTML5.fragment(html).traverse { |node| nodes << node if node.element? || node.comment? }
    nodes.map(&:name) + nodes.flat_map { |node| node.attribute_nodes.map { |attribute| "#{attribute.name}=#{attribute.value}" } }
  end

  describe "formatting" do
    [
      "<h1>One</h1><h2>Two</h2>",
      "<p><em>never</em> <strong>always</strong> <u>under</u> <del>gone</del> <mark>lit</mark></p>",
      "<p>H<sub>2</sub>O, 4<sup>th</sup>, <code>code</code></p>",
      '<p><span class="smallcaps">Small Caps</span></p>',
      "<p>One line<br>and another</p><hr><blockquote><p>A letter.</p></blockquote>",
      '<ol start="3" type="a"><li>c</li></ol><ul><li>d</li></ul>',
      '<table><thead><tr><th colspan="2">a</th></tr></thead><tbody><tr><td>1</td><td>2</td></tr></tbody></table>',
      '<p>A note.<a href="#fn1" id="fnref1"><sup>1</sup></a></p><section><ol><li id="fn1"><p>It.<a href="#fnref1">↩︎</a></p></li></ol></section>',
      "<p>“Curly” — café, 3 &lt; 4 &amp; 5</p>"
    ].each do |html|
      it "keeps #{html.truncate(60)}" do
        expect(Nokogiri::HTML5.fragment(clean(html)).to_html).to eq(Nokogiri::HTML5.fragment(html).to_html)
      end
    end

    it "survives the whole trip from a Word file" do
      html = clean(Pandoc.to_html(file_fixture("manuscript.docx").binread, from: "docx"))
      expect(html).to include("<h1>The Lamp</h1>", "<em>never</em>", "<hr>", 'href="#fn1"', "In her own handwriting.")
    end
  end

  describe "attacks" do
    {
      "a script tag" => "<script>alert(1)</script>",
      "a script inside a word" => "<scr<script>ipt>alert(1)</script>",
      "an onerror image" => "<img src=x onerror=alert(1)>",
      "an image from another site" => '<img src="https://evil.example/pixel.png">',
      "a click handler" => '<p onclick="alert(1)">x</p>',
      "a javascript: link" => '<a href="javascript:alert(1)">x</a>',
      "a javascript: link with a line break in it" => "<a href=\"java\nscript:alert(1)\">x</a>",
      "a javascript: link made to look like a footnote" => "<a href=\"javascript:alert(1)//\n#fn1\">x</a>",
      "a data: link" => '<a href="data:text/html;base64,PHNjcmlwdD4=">x</a>',
      "a link to another site" => '<a href="https://evil.example">x</a>',
      "a link to another site, without https:" => '<a href="//evil.example/#fn1">x</a>',
      "a style tag" => "<style>body { display: none }</style>",
      "covering the page with a style" => '<p style="position:fixed">x</p>',
      "covering the page with the app's own classes" => '<p class="fixed inset-0">x</p>',
      "running the app's own JavaScript" => '<p data-controller="refresh" data-turbo-method="delete">x</p>',
      "taking an ID the page uses" => '<h1 id="notice">x</h1>',
      "an embedded page" => '<iframe src="https://evil.example" srcdoc="<script>alert(1)</script>"></iframe>',
      "a form" => '<form action="https://evil.example"><input name="password"><button>Sign in</button></form>',
      "SVG" => '<svg><script>alert(1)</script><a xlink:href="javascript:alert(1)"><text>x</text></a></svg>',
      "a redirect" => '<meta http-equiv="refresh" content="0;url=https://evil.example"><base href="https://evil.example">',
      "HTML hidden in a comment" => "<!--<img src=x onerror=alert(1)>-->",
      "HTML hidden in a noscript" => '<noscript><p title="</noscript><img src=x onerror=alert(1)>"></noscript>',
      "HTML hidden in MathML" => '<math><mtext><table><mglyph><style><!--</style><img title="--&gt;&lt;img src=1 onerror=alert(1)&gt;"></table></mtext></math>'
    }.each do |name, html|
      it "removes #{name}" do
        allowed = %w[ p h1 table ]
        expect(parts(clean(html)) - allowed).to be_empty
        expect(parts(clean(html, keep_links: true)) - allowed - [ "id=notice" ]).to be_empty
      end
    end

    it "removes what's inside scripts and styles, and keeps the text of everything else it removes" do
      expect(clean("<p>a<script>b</script><style>c</style><a href='https://evil.example'>d</a><font>e</font></p>")).to eq("<p>ade</p>")
    end
  end

  describe "links within the document" do
    let(:html) { '<p><a href="#chapter-one">Chapter One</a></p><h1 id="chapter-one">Chapter One</h1><p id="other">x</p>' }

    it "are removed, along with the headings' IDs" do
      expect(clean(html)).to eq("<p>Chapter One</p><h1>Chapter One</h1><p>x</p>")
    end

    it "are kept when asked, with the headings' IDs" do
      expect(clean(html, keep_links: true)).to eq('<p><a href="#chapter-one">Chapter One</a></p><h1 id="chapter-one">Chapter One</h1><p>x</p>')
    end
  end

  # Rails can clean the same text more than once, so doing it again can't change anything.
  it "changes nothing the second time" do
    html = clean("<p>3 < 4 & 5 <sighed> &amp;lt;b&amp;gt; <b><p>x</b> <table>y<tr><td>z</table>&nbsp;")
    expect(clean(html)).to eq(html)
  end
end
