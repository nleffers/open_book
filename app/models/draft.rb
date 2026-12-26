# One version of a project's manuscript. Drafts number themselves within their project: 1, 2, 3. A
# number is never reused, even after its draft is deleted, so the project remembers the last one.
class Draft < ApplicationRecord
  # What a writer can be uploading or pasting, and what each one's chapters are called.
  FORMS = {
    "Novel or other book" => "chapter",
    "Short story" => "scene",
    "Poems" => "poem",
    "Stage or radio play" => "act",
    "Screenplay or TV script" => "scene",
    "Comic script" => "page",
    "Essay, paper or other non-fiction" => "section"
  }
  UNITS = FORMS.values.uniq

  belongs_to :project
  has_many :chapters, -> { order(:position) }, dependent: :destroy, inverse_of: :draft
  has_many :notifications, dependent: :delete_all

  # The writer sees every draft. A reader only sees the ones with something viewable in them.
  scope :visible_to, ->(user) {
    where(project: user.projects).or(where(project: user.reading, id: Chapter.viewable.select(:draft_id)))
  }

  # What the writer pasted, as HTML, if this draft didn't come from an upload.
  attr_accessor :manuscript
  # What they said it is, which is one of FORMS.
  attr_reader :form

  validates :unit, inclusion: { in: UNITS }
  validate :manuscript_has_words, :form_is_chosen, if: :manuscript

  before_create :take_the_next_number
  after_create -> { add_chapters(ManuscriptSplitter.new(manuscript, unit:).chapters) }, if: :manuscript

  def form=(form)
    @form = form
    self.unit = FORMS.fetch(form, "chapter")
  end

  # What the writer sees once its chapters are in.
  def saved_message
    "#{unit.pluralize.capitalize} saved. Readers can't see them until you tick them."
  end

  def comments
    Comment.where(chapter: chapters)
  end

  # The last draft before this one that readers can see something in.
  def earlier_draft
    project.drafts.where(number: ...number, id: Chapter.viewable.select(:draft_id)).order(:number).last
  end

  # What's different for readers since that draft: "New" or "Updated" for the ID of each chapter that is. To them, a
  # chapter they couldn't see before is new.
  def whats_new
    return {} unless earlier = earlier_draft

    seen = earlier.chapters.viewable.ids
    matches = matches_with(earlier)
    chapters.ids.index_with { |id|
      match = matches[id]
      next "New" unless match && match.earlier_id.in?(seen)

      "Updated" if match.updated
    }.compact
  end

  # Makes these chapters viewable, and hides the draft's others. Returns the ones readers couldn't see before.
  def make_viewable_only(chapter_ids)
    transaction do
      chapters.without_text.select do |chapter|
        newly_viewable = !chapter.viewable && chapter.id.in?(chapter_ids)
        chapter.update!(viewable: chapter.id.in?(chapter_ids))
        newly_viewable
      end
    end
  end

  # Tells every current invited reader who hasn't turned notifications off. Readers can only see a draft with a
  # viewable chapter. Returns how many were told.
  def notify_readers(new_draft:)
    return 0 unless chapters.viewable.exists?

    readerships = project.readerships.invited.includes(:user).select(&:wants_notifications?)
    readerships.each { |readership| readership.notify(draft: self, new_draft:) }
    readerships.size
  end

  # Takes a list of titles and text. If the writer numbered the chapters, those are their positions, and the number
  # comes off the title. Otherwise they go after the ones it has, in order, except a prologue, which is chapter 0.
  # One without any text (nil) isn't in this draft, and leaves a gap in the numbers.
  def add_chapters(list)
    with_lock do
      numbers = numbers_in(list)
      list = list.map { |chapter| { **chapter, title: chapter[:title][Chapter::NUMBERED, :name] || chapter[:title] } } if numbers
      (numbers || places_after_the_last(list)).zip(list).each do |position, chapter|
        chapters.create!(position:, **chapter) if chapter[:body_html]
      end
    end
  end

  private
    # Kept, because comparing means reading both drafts in full. A chapter's text never changes, and a draft only
    # ever gains chapters, so counting them is enough to know when to compare again.
    def matches_with(earlier)
      Rails.cache.fetch([ "chapter_matches", earlier.id, earlier.chapters.count, id, chapters.count ]) do
        ChapterMatcher.new(earlier.chapters, chapters).matches
      end
    end

    def manuscript_has_words
      errors.add(:base, "There's nothing in the box yet") if Nokogiri::HTML5.fragment(manuscript).text.blank?
    end

    def form_is_chosen
      errors.add(:base, "Choose what you're pasting") unless FORMS.key?(form)
    end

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
