require "rails_helper"

RSpec.describe Chapter, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters
  let(:chapter) { chapters(:opening) }

  def create_chapter(**attributes)
    drafts(:second).chapters.create!({ position: 1, body_html: "<p>Text</p>" }.merge(attributes))
  end

  # What's in the database itself, without Rails decrypting it.
  def stored(chapter, column)
    Chapter.connection.select_value("SELECT #{column} FROM chapters WHERE id = #{chapter.id}")
  end

  describe "encryption" do
    it "stores the title and text encrypted, and reads them back" do
      chapter = create_chapter(title: "The Letter", body_html: "<p>The lamp had gone out.</p>")
      expect(stored(chapter, :title)).not_to include("Letter")
      expect(stored(chapter, :body_html)).not_to include("lamp")

      chapter = Chapter.find(chapter.id)
      expect(chapter.title).to eq("The Letter")
      expect(chapter.body_html).to eq("<p>The lamp had gone out.</p>")
    end

    it "compresses the text first" do
      text = "<p>The lamp had gone out twice that week.</p>" * 200
      expect(stored(create_chapter(body_html: text), :body_html).bytesize).to be < text.bytesize
    end
  end

  describe "text" do
    it "can't be changed" do
      expect { chapter.update(body_html: "<p>Different</p>") }.to raise_error(ActiveRecord::ReadonlyAttributeError)
      expect(chapter.reload.body_html).to eq("<p>The lamp had gone out twice that week.</p>")
    end

    it "is cleaned before it's saved" do
      chapter = create_chapter(body_html: '<p onclick="alert(1)">The <em>lamp</em></p><script>alert(1)</script>')
      expect(chapter.reload.body_html).to eq("<p>The <em>lamp</em></p>")
    end

    it "can be empty, for a placeholder chapter" do
      expect(create_chapter(body_html: "").reload.body_html).to eq("")
    end

    it "can't be missing" do
      expect { create_chapter(body_html: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "has its words alone, for finding a comment's passage" do
      expect(create_chapter(body_html: "<p>Salt &amp; <em>lamp</em></p>\n<p>oil</p>").text).to eq("Salt & lamp\noil")
    end

    it "finds a comment's passage the way the browser counts, where most emoji are two" do
      chapter = create_chapter(body_html: "<p>Hi 😀 there, <em>reader</em>.</p>")
      expect(chapter.passage(0, 2)).to eq("Hi")
      expect(chapter.passage(6, 11)).to eq("there")
      expect(chapter.passage(3, 5)).to eq("😀")
      expect(chapter.passage(4, 11)).to eq("\uFFFD there")
      expect(chapter.passage(500, 510)).to eq("")
    end
  end

  it "can change its other fields" do
    chapter.update!(title: "The Second Letter", viewable: false)
    expect(chapter.reload).to have_attributes(title: "The Second Letter", viewable: false)
  end

  it "starts hidden, and doesn't need a title" do
    expect(create_chapter).to have_attributes(title: nil, viewable: false)
  end

  it "is shown with its number, unless that's all its title is" do
    titles = [ "The Storm", "Chapter 7", "7", "Chapter 9", nil, "" ].map { |title| Chapter.new(draft: drafts(:first), position: 7, title:).display_title }
    expect(titles).to eq([ "7. The Storm", "Chapter 7", "7", "7. Chapter 9", "Chapter 7", "Chapter 7" ])
  end

  it "is called what its draft says" do
    titles = [ "The Storm", "Scene 7", nil ].map { |title| Chapter.new(draft: Draft.new(unit: "scene"), position: 7, title:).display_title }
    expect(titles).to eq([ "7. The Storm", "Scene 7", "Scene 7" ])
  end

  it "knows its number whatever its draft calls it" do
    expect(Draft::UNITS.map { |unit| "#{unit.capitalize} 7: Rain"[Chapter::NUMBERED, :number] }).to all(eq("7"))
    expect(Chapter::UNIT.split("|")).to match_array(Draft::UNITS)
  end

  it "has a position no other chapter in its draft has" do
    expect(drafts(:first).chapters.build(position: 1, body_html: "")).not_to be_valid
    expect(drafts(:second).chapters.build(position: 1, body_html: "")).to be_valid
  end

  it "can't be deleted on its own" do
    expect(chapter.destroy).to be(false)
    expect(chapter.errors[:base]).to include("A chapter can't be deleted on its own, only with its draft")
    expect { drafts(:first).chapters.destroy(chapter) }.to raise_error(ActiveRecord::RecordNotDestroyed)
    expect(Chapter.exists?(chapter.id)).to be(true)
  end
end
