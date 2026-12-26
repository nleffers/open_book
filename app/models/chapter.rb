# One chapter of a draft, as HTML. Position is its number: the one its writer gave it, or else its place in the
# order it was uploaded. The prologue is chapter 0.
class Chapter < ApplicationRecord
  # The same names as Draft::UNITS.
  UNIT = "chapter|scene|poem|act|page|section"

  # "Chapter 17: The Storm", "Scene 17", "17. The Storm" or "17", but not "12 Angry Men".
  NUMBERED = /\A(?:
    (?:#{UNIT})\s+(?<number>\d{1,3}) (?:(?:\s*[:—–]\s*|\s*[.-]\s+|\s+)(?<name>\S.*))? |
    (?<number>\d{1,3}) (?:(?:\s*[:—–]\s*|\s*[.-]\s+)(?<name>\S.*))?
  )\z/ix

  belongs_to :draft
  has_many :reads, class_name: "ChapterRead", dependent: :delete_all
  has_many :comments, dependent: :destroy
  # When it's on Open Mic.
  has_one :posting, dependent: :destroy

  scope :viewable, -> { where(viewable: true) }
  # The writer sees every chapter. A reader only sees the viewable ones.
  scope :visible_to, ->(user) {
    where(draft: Draft.where(project: user.projects)).or(viewable.where(draft: Draft.where(project: user.reading)))
  }
  # For lists, so they don't load every chapter's text.
  scope :without_text, -> { select(column_names - [ "body_html" ]) }

  # Rails compresses the text with zlib, then encrypts it. The title is encrypted too, so neither can
  # be searched or sorted in the database.
  encrypts :title, :body_html

  # Cleaned whenever it's set, so nothing that creates a chapter can forget to.
  normalizes :body_html, with: ->(html) { ManuscriptHtml.sanitize(html) }

  # The text never changes after it's created: a revised chapter goes in a new draft. An empty
  # chapter ("") is allowed, as a placeholder.
  attr_readonly :body_html

  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, uniqueness: { scope: :draft_id }

  # Chapters are only deleted along with their draft.
  before_destroy :refuse_to_be_deleted_alone, unless: :destroyed_by_association

  def self.prologue?(title)
    title.to_s.match?(ManuscriptSplitter::PROLOGUE)
  end

  def self.epilogue?(title)
    title.to_s.match?(ManuscriptSplitter::EPILOGUE)
  end

  # With its number, such as "17. The Storm", unless that's all the title is.
  def display_title
    return "#{draft.unit.capitalize} #{position}" if title.blank?

    title.match?(/\A((#{UNIT})\s+)?#{position}\z/i) ? title : "#{position}. #{title}"
  end

  # Its words alone, as they are on the page.
  def text
    @text ||= Nokogiri::HTML5.fragment(ManuscriptHtml.sanitize(body_html)).text
  end

  # The words a comment is on. Its offsets come from the browser, which counts in UTF-16: most emoji are two, where Ruby
  # counts one. Each unit is two bytes. Half an emoji becomes a "\uFFFD".
  def passage(start_offset, end_offset)
    words = text.encode("UTF-16LE").byteslice(start_offset * 2, (end_offset - start_offset) * 2) || +""
    words.force_encoding("UTF-16LE").encode("UTF-8", invalid: :replace)
  end

  private
    def refuse_to_be_deleted_alone
      errors.add(:base, "A chapter can't be deleted on its own, only with its draft")
      throw :abort
    end
end
