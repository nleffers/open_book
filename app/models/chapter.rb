# One chapter of a draft, as HTML. Position is its place in the draft, in the order it was uploaded. The
# prologue is chapter 0.
class Chapter < ApplicationRecord
  belongs_to :draft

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

  def display_title
    title.presence || "Chapter #{position}"
  end

  private
    def refuse_to_be_deleted_alone
      errors.add(:base, "A chapter can't be deleted on its own, only with its draft")
      throw :abort
    end
end
