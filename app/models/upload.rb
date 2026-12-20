# A Word file on its way to becoming chapters. The file is deleted as soon as its chapters are saved, or
# something stops them from being.
class Upload < ApplicationRecord
  FAILURES = {
    "unreadable" => "We couldn't read that file. It may be damaged, or not the type its name says it is.",
    "too_long" => "That file took too long to convert. Try uploading fewer chapters at a time.",
    "too_big" => "That file needs more memory than we have. Try uploading fewer chapters at a time.",
    "unexpected" => "Something went wrong while converting that file. Please upload it again."
  }

  SIZE_LIMIT = 10.megabytes

  belongs_to :project
  has_one_attached :file

  enum :status, %w[ waiting converting converted failed ].index_by(&:itself)
  enum :file_type, %w[ docx ].index_by(&:itself), validate: { message: "must be Word (.docx)" }

  # Whether the chapters start a "new" draft or go at the end of the "current" one.
  attr_accessor :destination

  scope :unfinished, -> { where(status: %i[ waiting converting ]) }
  # Anything still here after this long was cut off: converting takes a few minutes at most.
  scope :left_behind, -> { joins(:file_attachment).where(updated_at: ..30.minutes.ago) }

  before_validation :work_out_the_file_type, on: :create
  before_validation -> { self.destination = "new" if project&.drafts&.none? }, on: :create

  validates :file, presence: true, on: :create
  validate :file_is_small_enough, on: :create
  validates :destination, inclusion: { in: %w[ new current ], message: "must be a new draft or the current one" }, on: :create

  # The file's own name could give away the title, and this table isn't encrypted.
  before_create { file.blob.filename = "manuscript" }
  # Has to come after has_one_attached, which saves the file in the same kind of callback.
  after_create_commit { ConvertUploadJob.perform_later(self, destination) }

  def self.clear_left_behind
    left_behind.find_each { |upload| upload.unfinished? ? upload.fail_with("unexpected") : upload.file.purge }
  end

  def unfinished?
    waiting? || converting?
  end

  # Converts the file, splits it into chapters and saves them. Either every chapter is saved, or none are.
  def convert(destination)
    converting!
    chapters = ManuscriptSplitter.new(Pandoc.to_html(file.download, from: "docx")).chapters

    finish(status: :converted) do
      draft = destination == "current" ? project.drafts.last : project.drafts.create!
      draft.add_chapters(chapters)
    end
  rescue Pandoc::Error => error
    fail_with error.reason
  end

  def fail_with(reason)
    finish status: :failed, failure: reason
  end

  def failure_message
    FAILURES[failure]
  end

  private
    def work_out_the_file_type
      self.file_type ||= file.filename.extension.downcase if file.attached?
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
