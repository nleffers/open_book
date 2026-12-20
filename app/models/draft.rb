# One version of a project's manuscript. Drafts number themselves within their project: 1, 2, 3. A
# number is never reused, even after its draft is deleted, so the project remembers the last one.
class Draft < ApplicationRecord
  belongs_to :project
  has_many :chapters, -> { order(:position) }, dependent: :destroy

  # The writer sees every draft. A reader only sees the ones with something viewable in them.
  scope :visible_to, ->(user) {
    where(project: user.projects).or(where(project: user.reading, id: Chapter.viewable.select(:draft_id)))
  }

  before_create :take_the_next_number

  # Makes these chapters viewable, and hides the draft's others.
  def make_viewable_only(chapter_ids)
    transaction do
      chapters.without_text.each { |chapter| chapter.update!(viewable: chapter.id.in?(chapter_ids)) }
    end
  end

  # Adds chapters after the ones it has, except a prologue, which is chapter 0. Takes a list of titles and text.
  def add_chapters(list)
    list = list.dup

    with_lock do
      chapters.create!(position: 0, **list.shift) if Chapter.prologue?(list.first[:title]) && !chapters.exists?(position: 0)
      position = chapters.maximum(:position).to_i
      list.each { |attributes| chapters.create!(position: position += 1, **attributes) }
    end
  end

  private
    # Locks the project's row, so two uploads at once can't get the same number.
    def take_the_next_number
      self.number = Project.lock.find(project_id).increment!(:last_draft_number).last_draft_number
    end
end
