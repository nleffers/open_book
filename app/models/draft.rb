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

  # Takes a list of titles and text. If the writer numbered the chapters, those are their positions, and the number
  # comes off the title. Otherwise they go after the ones it has, in order, except a prologue, which is chapter 0.
  def add_chapters(list)
    with_lock do
      numbers = numbers_in(list)
      list = list.map { |chapter| { **chapter, title: chapter[:title][Chapter::NUMBERED, :name] || chapter[:title] } } if numbers
      (numbers || places_after_the_last(list)).zip(list).each { |position, chapter| chapters.create!(position:, **chapter) }
    end
  end

  private
    # The numbers the writer gave these chapters, or nil if they can't all be used: some have none, or one is
    # repeated or taken. A prologue at the start and an epilogue at the end don't need one.
    def numbers_in(list)
      numbers = list.map { |chapter| chapter[:title].to_s[Chapter::NUMBERED, :number]&.to_i }
      return if numbers.none?

      numbers[0] ||= 0 if Chapter.prologue?(list.first[:title])
      numbers[-1] ||= [ *numbers.compact, *chapters.pluck(:position) ].max + 1 if Chapter.epilogue?(list.last[:title])
      numbers if numbers.all? && numbers.uniq == numbers && !chapters.exists?(position: numbers)
    end

    def places_after_the_last(list)
      first = chapters.maximum(:position).to_i + 1
      prologue = Chapter.prologue?(list.first[:title]) && !chapters.exists?(position: 0)
      prologue ? [ 0, *first...(first + list.size - 1) ] : [ *first...(first + list.size) ]
    end

    # Locks the project's row, so two uploads at once can't get the same number.
    def take_the_next_number
      self.number = Project.lock.find(project_id).increment!(:last_draft_number).last_draft_number
    end
end
