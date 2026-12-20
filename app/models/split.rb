# The writer's choices on the review page: how their upload becomes chapters. Saving creates the chapters
# and deletes the upload.
class Split
  include ActiveModel::Model

  FRONT_MATTER = "Front matter"

  # way: how to split it (see ManuscriptSplitter). kept: the places in the list of the chapters left
  # ticked, or nil for all of them. front: "keep" or "leave_out". destination: "new" or "current" draft.
  attr_accessor :upload, :way, :front, :destination
  attr_reader :kept, :draft

  validates :destination, inclusion: { in: %w[ new current ], message: "isn't chosen. Start a new draft, or add to the current one" }
  validates :front, inclusion: { in: %w[ keep leave_out ], message: "needs a decision. Keep it as a chapter, or leave it out" }, if: -> { chapters.any? && front_matter? }
  validate :has_chapters
  validate :current_draft_exists, if: -> { destination == "current" }

  def self.human_attribute_name(name, options = {})
    { "front" => "The text before the first chapter", "destination" => "The draft" }[name.to_s] || super
  end

  def kept=(places)
    @kept = places&.compact_blank&.map(&:to_i)
  end

  def keeps?(index)
    kept.nil? || index.in?(kept)
  end

  def splitter
    @splitter ||= ManuscriptSplitter.new(upload.html, way:)
  end

  def current_draft
    @current_draft ||= upload.project.drafts.last
  end

  # Includes any chapters that were unticked before the first one left.
  def front_matter
    sections.first
  end

  def front_matter?
    front_matter.any?
  end

  def save
    return false unless valid?

    # Locked, so saving twice at once can't create the chapters twice.
    upload.with_lock do
      @draft = destination == "new" ? upload.project.drafts.create! : current_draft.lock!
      add_chapters
      upload.destroy!
    end
    true
  end

  def chapters
    sections.last
  end

  private
    def sections
      @sections ||= splitter.keep(splitter.chapters.each_index.select { |index| keeps?(index) })
    end

    def add_chapters
      position = draft.chapters.maximum(:position).to_i
      new_chapters = chapters.map { |chapter| { title: chapter.title, body_html: splitter.html_for(chapter) } }
      new_chapters.unshift(title: FRONT_MATTER, body_html: splitter.html(front_matter)) if front_matter? && front == "keep"
      new_chapters.each { |attributes| draft.chapters.create!(position: position += 1, **attributes) }
    end

    def has_chapters
      errors.add(:base, "Tick at least one chapter") if chapters.empty?
    end

    def current_draft_exists
      errors.add(:base, "There's no draft to add to yet") unless current_draft
    end
end
