require "rails_helper"

RSpec.describe ScrivenerProject do
  def chapters(*items, **options)
    described_class.new(scrivener_file(*items, **options)).drafts([]).first.map(&:values)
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

  describe "folders" do
    let(:items) { [ [ "Draft 1", [ [ "A", [ [ "1", "Old." ] ] ] ] ], [ "Notes", "Text." ], [ "Draft 2", [ [ "B", [ [ "2", "New." ] ] ] ] ] ] }

    it "are the ones with chapters in them" do
      expect(described_class.new(scrivener_file(*items)).folders.map(&:to_h)).to eq([ { id: "ID-Draft 1", title: "Draft 1" }, { id: "ID-Draft 2", title: "Draft 2" } ])
    end

    it "are empty when there's nothing to choose" do
      [ [ [ "A", [ [ "1", "Text." ] ] ] ], items.first(2) ].each do |list|
        expect(described_class.new(scrivener_file(*list)).folders).to be_empty
      end
    end

    it "can each be a draft, or all be one" do
      project = described_class.new(scrivener_file(*items))
      titles = ->(ids) { project.drafts(ids).map { |draft| draft.pluck(:title) } }
      expect(titles.([ "ID-Draft 2", "ID-Draft 1" ])).to eq([ [ "A" ], [ "B" ] ])
      expect(titles.([])).to eq([ [ "A", "Notes", "B" ] ])
    end
  end

  it "can be zipped with or without its own folder, or by Finder" do
    expect(chapters([ "One", "Text." ], path: "").size).to eq(1)
    expect(chapters([ "One", "Text." ], path: "Café.scriv/").size).to eq(1)
    expect(chapters([ "One", "Text." ], extra: { "__MACOSX/The Lighthouse.scriv/._The Lighthouse.scrivx" => "junk" }).size).to eq(1)
  end

  describe "files it can't read" do
    def reason_for(file)
      described_class.new(file).drafts([])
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
