require "rails_helper"

RSpec.describe ScrivenerProject do
  def chapters(*items, **options)
    described_class.new(scrivener_file(*items, **options)).drafts.first.map(&:values)
  end

  describe "chapters" do
    it "are the folders of scenes, in Scrivener's order, with a break between scenes" do
      expect(chapters([ "The Letter", [ [ "1", "She read it." ], [ "2", "Twice." ] ] ], [ "The Storm", [ [ "3", "Rain." ] ] ])).to eq([
        [ "The Letter", "<p>She read it.</p>\n<hr><p>Twice.</p>\n" ], [ "The Storm", "<p>Rain.</p>\n" ]
      ])
    end

    it "can be a scene outside any folder" do
      expect(chapters([ "Prologue", "Long ago." ])).to eq([ [ "Prologue", "<p>Long ago.</p>\n" ] ])
    end

    it "leave out empty scenes, but not empty chapters" do
      expect(chapters([ "One", [ [ "1", "Text." ], [ "2", nil ], [ "3", "" ] ] ], [ "Two", [] ])).to eq([ [ "One", "<p>Text.</p>\n" ], [ "Two", "" ] ])
    end

    it "have no title if they're only called Chapter, so they're shown with their number" do
      expect(chapters([ "Chapter", [ [ "1", "Text." ] ] ]).first.first).to be_nil
    end

    it "keep their paragraphs, formatting and backslashes" do
      html = chapters([ "One", "First.\\\n{\\i Second.}\\\nA slash \\\\\nhere." ]).first.last
      expect(html).to include("<p>First.</p>", "<p><em>Second.</em></p>", "A slash \\")
      expect(html).not_to include("<br")
    end
  end

  # As Scrivener 3 writes them.
  describe "a scene's inline notes" do
    def annotation(text) = "\\{\\\\Scrv_annot \\\\color=\\{\\\\R=0.6\\\\G=0.0\\\\B=0.0\\} \\\\text=#{text}\\\\end_Scrv_annot\\}"
    def footnote(text) = "\\{\\\\Scrv_fn=#{text}\\\\end_Scrv_fn\\}"
    def html_of(*scenes) = chapters([ "One", scenes.map.with_index { |text, index| [ index.to_s, text ] } ]).first.last

    it "are left out, if they're the writer's private notes" do
      expect(html_of("The lamp#{annotation(" Too slow?")} went out.")).to eq("<p>The lamp went out.</p>\n")
      expect(html_of("One.#{annotation("a")} Two.#{annotation("b")} Three.")).to eq("<p>One. Two. Three.</p>\n")
      expect(html_of("It was#{annotation("First.\\\nSecond.")} dark.\\\n#{annotation("Alone.")}\\\nRain.")).to eq("<p>It was dark.</p>\n<p>Rain.</p>\n")
    end

    it "don't change the formatting of the text around them" do
      expect(html_of("{\\i He slept#{annotation("\\i0\\b why?")} badly.}")).to eq("<p><em>He slept badly.</em></p>\n")
    end

    it "leave out a scene that has nothing else in it" do
      expect(html_of("Rain.", annotation("Write this one."))).to eq("<p>Rain.</p>\n")
    end

    it "are left out of snapshots too" do
      file = scrivener_file([ "One", [ [ "1", "Now." ] ] ], snapshots: { "1" => [ [ "First Draft", "2024-04-08 04:13:57 -0600", "Then#{annotation("Cut?")}." ] ] })
      expect(described_class.new(file).drafts([ "DRAFT:0" ])).to eq([ [ { title: "One", body_html: "<p>Then.</p>\n" } ] ])
    end

    it "become footnotes, if that's what they are, numbered through the chapter and listed at its end" do
      html = html_of("Lamp#{footnote("A {\\i real} one.")}, stairs#{footnote("Two.")}.", "No notes.", "Rain#{footnote("Three.#{annotation("Check.")}")}.")
      page = Nokogiri::HTML5.fragment(ManuscriptHtml.sanitize(html))

      expect(page.css("p > a > sup").map(&:text)).to eq(%w[ 1 2 3 ])
      expect(page.css("p > a[id]").map { |link| [ link["id"], link["href"] ] }).to eq([ %w[ fnref1 #fn1 ], %w[ fnref2 #fn2 ], %w[ fnref3 #fn3 ] ])
      expect(page.css("section").sole.css("li").map { |note| [ note["id"], note.text.strip, note.at_css("a")["href"] ] }).to eq([
        [ "fn1", "A real one.↩︎", "#fnref1" ], [ "fn2", "Two.↩︎", "#fnref2" ], [ "fn3", "Three.↩︎", "#fnref3" ]
      ])
      expect(page.children.last.name).to eq("section")
    end

    it "keep their text, if it only has its formatting preserved" do
      expect(html_of("Some \\{\\\\Scrv_ps=kept\\\\end_Scrv_ps\\} words.")).to eq("<p>Some kept words.</p>\n")
    end

    it "aren't confused with braces and backslashes in the text" do
      expect(html_of("Type \\{ or \\\\end_Scrv_annot\\} here.")).to eq("<p>Type { or \\end_Scrv_annot} here.</p>\n")
    end
  end

  describe "folders" do
    let(:items) { [ [ "Draft 1", [ [ "A", [ [ "1", "Old." ] ] ] ] ], [ "Notes", "Text." ], [ "Draft 2", [ [ "B", [ [ "2", "New." ] ] ] ] ] ] }

    def ids(project) = project.folders.map { |folder| [ folder.title, folder.versions.map(&:id) ] }

    it "are the whole Draft folder, and the ones in it with chapters" do
      project = described_class.new(scrivener_file(*items))
      expect(ids(project)).to eq([ [ "My book", [ "DRAFT:current" ] ], [ "Draft 1", [ "ID-Draft 1:current" ] ], [ "Draft 2", [ "ID-Draft 2:current" ] ] ])
      expect(project.folders.map(&:everything)).to eq([ true, false, false ])
      expect(project).to be_choice
    end

    it "are only the Draft folder when there's nothing to choose" do
      [ [ [ "A", [ [ "1", "Text." ] ] ] ], items.first(2) ].each do |list|
        project = described_class.new(scrivener_file(*list))
        expect(ids(project)).to eq([ [ "My book", [ "DRAFT:current" ] ] ])
        expect(project).not_to be_choice
      end
    end

    it "can each be a draft, or all be one" do
      project = described_class.new(scrivener_file(*items))
      titles = ->(ids) { project.drafts(ids).map { |draft| draft.pluck(:title) } }
      expect(titles.([ "ID-Draft 2:current", "ID-Draft 1:current" ])).to eq([ [ "A" ], [ "B" ] ])
      expect(titles.([ "DRAFT:current" ])).to eq([ [ "A", "Notes", "B" ] ])
      expect(titles.([ "nope" ])).to eq([])
    end
  end

  describe "snapshots" do
    let(:items) do
      [ [ "Attempt 1", [ [ "A", [ [ "1", "Now one." ], [ "2", nil ] ] ], [ "B", [ [ "3", "Now three." ] ] ] ] ], [ "Attempt 2", [ [ "C", [ [ "4", "Now four." ] ] ] ] ] ]
    end
    let(:snapshots) do
      {
        "1" => [ [ "Second Draft", "2024-05-08 13:52:42 -0600", "Second one." ], [ "First Draft", "2024-04-08 04:13:57 -0600", "First {\\i one}.\\\nMore." ] ],
        "2" => [ [ "First Draft", "2024-04-08 04:14:02 -0600", "First two." ] ],
        "3" => [ [ "Second Draft", "2024-05-08 13:55:00 +0100", "" ] ]
      }
    end
    let(:project) { described_class.new(scrivener_file(*items, snapshots:)) }

    it "are listed by name for each folder, oldest first, and then its current text" do
      versions = project.folders.map { |folder| folder.versions.map { |version| [ version.id, version.snapshot, version.scenes ] } }
      expect(versions).to eq([
        [ [ "DRAFT:0", "First Draft", 2 ], [ "DRAFT:1", "Second Draft", 2 ], [ "DRAFT:current", nil, nil ] ],
        [ [ "ID-Attempt 1:0", "First Draft", 2 ], [ "ID-Attempt 1:1", "Second Draft", 2 ], [ "ID-Attempt 1:current", nil, nil ] ],
        [ [ "ID-Attempt 2:current", nil, nil ] ]
      ])
    end

    it "are something to choose, even in one folder" do
      expect(described_class.new(scrivener_file(items.first, snapshots:))).to be_choice
    end

    it "make a draft without the text of scenes and chapters that don't have one, or have a blank one" do
      first, second, current = project.drafts([ "ID-Attempt 1:0", "ID-Attempt 1:1", "ID-Attempt 1:current" ]).map { |draft| draft.map(&:values) }
      expect(first).to eq([ [ "A", "<p>First <em>one</em>.</p>\n<p>More.</p>\n<hr><p>First two.</p>\n" ], [ "B", nil ] ])
      expect(second).to eq([ [ "A", "<p>Second one.</p>\n" ], [ "B", nil ] ])
      expect(current).to eq([ [ "A", "<p>Now one.</p>\n" ], [ "B", "<p>Now three.</p>\n" ] ])
    end

    it "use the newest one if a scene has two with the same name, and count the scene once" do
      snapshots["1"] = [ [ "First Draft", "2024-04-08 04:13:57 -0600", "Older." ], [ "First Draft", "2024-04-09 04:13:57 -0600", "Newer." ] ]
      expect(project.folders.first.versions.first.scenes).to eq(2)
      expect(project.drafts([ "DRAFT:0" ]).first.first[:body_html]).to eq("<p>Newer.</p>\n<hr><p>First two.</p>\n")
    end

    it "are left out if they're of something outside the Draft folder" do
      snapshots["Research"] = [ [ "Removed", "2024-04-08 04:13:57 -0600", "Notes." ] ]
      expect(project.folders.first.versions.map(&:snapshot)).to eq([ "First Draft", "Second Draft", nil ])
    end

    it "don't stop the current text being imported if their list is damaged" do
      file = scrivener_file(items.first, extra: { "The Lighthouse.scriv/Snapshots/ID-1.snapshots/index.xml" => "<Snapshots><Snap" })
      expect(described_class.new(file)).not_to be_choice
      expect(described_class.new(file).drafts.first.size).to eq(2)
    end
  end

  it "can be zipped with or without its own folder, or by Finder" do
    expect(chapters([ "One", "Text." ], path: "").size).to eq(1)
    expect(chapters([ "One", "Text." ], path: "Café.scriv/").size).to eq(1)
    expect(chapters([ "One", "Text." ], extra: { "__MACOSX/The Lighthouse.scriv/._The Lighthouse.scrivx" => "junk" }).size).to eq(1)
  end

  describe "files it can't read" do
    def reason_for(file)
      described_class.new(file).drafts
      nil
    rescue described_class::Error => error
      error.reason
    end

    it "are refused" do
      expect(reason_for("not a zip")).to eq("unreadable")
      expect(reason_for(word_file("Text."))).to eq("unreadable")
      expect(reason_for(scrivener_file(outline: "<ScrivenerProject><Binder>"))).to eq("unreadable")
      expect(reason_for(scrivener_file(outline: "<ScrivenerProject/>"))).to eq("unreadable")
      expect(reason_for(scrivener_file([ "One", "Text." ]).sub("PK\x01\x02".b, "PK\x09\x09".b))).to eq("unreadable")
    end

    it "include older Scrivener projects, which don't have UUIDs" do
      expect(reason_for(scrivener_file(outline: '<ScrivenerProject><Binder><BinderItem ID="0" Type="DraftFolder"/></Binder></ScrivenerProject>'))).to eq("unreadable")
    end

    it "include ones that unpack to too much" do
      stub_const("#{described_class}::SIZE_LIMIT", 10.kilobytes)
      expect(reason_for(scrivener_file([ "One", "x" * 6.kilobytes ]))).to be_nil
      expect(reason_for(scrivener_file([ "One", "x" * 6.kilobytes ], [ "Two", "x" * 6.kilobytes ]))).to eq("too_big")
    end
  end
end
