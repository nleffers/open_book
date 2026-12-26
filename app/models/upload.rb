# A Word file or Scrivener project on its way to becoming chapters. The file is deleted as soon as its chapters
# are saved, or something stops them from being.
class Upload < ApplicationRecord
  FAILURES = {
    "unreadable" => "We couldn't read that file. It may be damaged, or not the type its name says it is.",
    "too_long" => "That file took too long to convert. Try uploading fewer chapters at a time.",
    "too_big" => "That file needs more memory than we have. Try uploading fewer chapters at a time.",
    "not_chosen" => "We deleted that file because nobody chose what to import. Please upload it again.",
    "unexpected" => "Something went wrong while converting that file. Please upload it again."
  }

  SIZE_LIMIT = 10.megabytes

  belongs_to :project
  has_one_attached :file

  enum :status, %w[ waiting converting choosing converted failed ].index_by(&:itself)
  enum :file_type, %w[ docx scrivener ].index_by(&:itself), validate: { message: "must be Word (.docx) or a zipped Scrivener project" }

  # Whether the chapters start a "new" draft or go at the end of the "current" one.
  attr_accessor :destination
  # What the writer says is in a Word file, which is one of Draft::FORMS. A Scrivener project says so itself.
  attr_accessor :form

  scope :unfinished, -> { where(status: %i[ waiting converting choosing ]) }
  # Anything still here after this long was cut off, because converting takes a few minutes at most, or the writer
  # never chose what to import.
  scope :left_behind, -> { joins(:file_attachment).where(updated_at: ..30.minutes.ago) }

  before_validation :work_out_the_file_type, on: :create
  # A Scrivener project is a whole book, so it always starts new drafts.
  before_validation -> { self.destination = "new" if scrivener? || project&.drafts&.none? }, on: :create

  validates :file, presence: true, on: :create
  validate :file_is_small_enough, on: :create
  validates :destination, inclusion: { in: %w[ new current ], message: "must be a new draft or the current one" }, on: :create
  # The current draft already has a name for its chapters.
  validate :form_is_chosen, on: :create, if: -> { docx? && destination == "new" }

  # The file's own name could give away the title, and this table isn't encrypted.
  before_create { file.blob.filename = "manuscript" }
  # Has to come after has_one_attached, which saves the file in the same kind of callback.
  after_create_commit { ConvertUploadJob.perform_later(self, destination, unit: Draft::FORMS.fetch(form, "chapter")) }

  def self.clear_left_behind
    left_behind.find_each do |upload|
      next upload.file.purge unless upload.unfinished?

      upload.fail_with(upload.choosing? ? "not_chosen" : "unexpected")
    end
  end

  def unfinished?
    waiting? || converting? || choosing?
  end

  # Converts the file and saves its chapters. Either every chapter is saved, or none are. If a Scrivener project has
  # several folders or snapshots that could be drafts, this stops to let the writer choose, and runs again with their
  # choice. The unit is what to call a Word file's chapters.
  def convert(destination, version_ids = nil, unit: "chapter")
    converting!
    source = scrivener_project if scrivener?
    return choosing! if version_ids.blank? && source&.choice?

    current = project.drafts.last if destination == "current"
    unit = current&.unit || source&.unit || unit
    drafts = source ? source.drafts(version_ids) : [ ManuscriptSplitter.new(WordFile.new(file.download).to_html, unit:).chapters ]
    finish(status: :converted) do
      drafts.each { |chapters| (current || project.drafts.create!(unit:)).add_chapters(chapters) }
    end
    # So the first person to open the draft doesn't wait for it to be compared with the one before.
    project.drafts.last.whats_new
  rescue Pandoc::Error, ScrivenerProject::Error => error
    fail_with error.reason
  end

  # The folders in a Scrivener project, with the versions of each that the writer can choose from.
  def folders
    scrivener_project.folders
  end

  # Makes a draft from each of these versions.
  def choose(version_ids)
    chosen = with_lock { choosing? && waiting! }
    ConvertUploadJob.perform_later(self, "new", version_ids) if chosen
  end

  def fail_with(reason)
    finish status: :failed, failure: reason
  end

  def failure_message
    FAILURES[failure]
  end

  private
    def work_out_the_file_type
      return unless file.attached?

      extension = file.filename.extension.downcase
      self.file_type ||= extension.in?(%w[ zip scriv ]) ? "scrivener" : extension
    end

    def scrivener_project
      ScrivenerProject.new(file.download)
    end

    def form_is_chosen
      errors.add(:base, "Choose what you're uploading") unless Draft::FORMS.key?(form)
    end

    def file_is_small_enough
      return unless file.attached? && file.blob.byte_size > SIZE_LIMIT

      errors.add(:file, "is too big. The limit is #{SIZE_LIMIT / 1.megabyte} MB")
    end

    # Deletes the file last, so a conversion that's cut off before this can still run again.
    def finish(result)
      transaction do
        yield if block_given?
        update!(result)
      end
      file.purge
    end
end
