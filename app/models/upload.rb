# A manuscript file on its way to becoming chapters. The file is deleted as soon as it's converted, or
# fails to be. The HTML stays until the writer has reviewed how it splits into chapters, for up to a week.
class Upload < ApplicationRecord
  FAILURES = {
    "unreadable" => "We couldn't read that file. It may be damaged, or not the type its name says it is.",
    "too_long" => "That file took too long to convert. Try uploading fewer chapters at a time.",
    "too_big" => "That file needs more memory than we have. Try uploading fewer chapters at a time.",
    "unexpected" => "Something went wrong while converting that file. Please upload it again."
  }

  FILE_TYPES = { "docx" => "docx", "md" => "markdown", "markdown" => "markdown", "txt" => "text" }
  SIZE_LIMITS = { "docx" => 10.megabytes, "markdown" => 3.megabytes, "text" => 3.megabytes }

  # Reading HTML takes about 5 KB of memory a tag, so a small file of nothing but line breaks could use
  # up the server's. A 400,000-word novel has about 60,000 tags.
  MOST_TAGS = 100_000

  belongs_to :project
  has_one_attached :file

  enum :status, %w[ waiting converting converted failed ].index_by(&:itself)
  enum :file_type, %w[ docx markdown text ].index_by(&:itself),
    validate: { message: "must be Word (.docx), Markdown (.md) or plain text (.txt)" }

  encrypts :html
  normalizes :html, with: ->(html) { ManuscriptHtml.sanitize(html, keep_links: true) }

  # Anything still here after this long was cut off: converting takes a few minutes at most.
  scope :left_behind, -> { joins(:file_attachment).where(updated_at: ..30.minutes.ago) }

  # A week without being reviewed, or since it failed.
  scope :abandoned, -> { where(status: %i[ converted failed ], updated_at: ..7.days.ago) }
  # For lists, so they don't load whole manuscripts.
  scope :without_html, -> { select(column_names - [ "html" ]) }

  before_validation :work_out_the_file_type, on: :create

  validates :file, presence: true, on: :create
  validate :file_is_small_enough, on: :create

  # The file's own name could give away the title, and this table isn't encrypted.
  before_create { file.blob.filename = "manuscript" }
  # Has to come after has_one_attached, which saves the file in the same kind of callback.
  after_create_commit { ConvertUploadJob.perform_later(self) }

  def self.clear_left_behind
    left_behind.find_each { |upload| upload.unfinished? ? upload.fail_with("unexpected") : upload.file.purge }
  end

  def self.clear_abandoned
    abandoned.without_html.find_each(&:destroy!)
  end

  def unfinished?
    waiting? || converting?
  end

  def convert
    converting!
    html = converted_file
    raise Pandoc::Error.new("too_big") if html.count("<") > MOST_TAGS
    finish status: :converted, html:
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
    def converted_file
      case file_type
      when "docx" then Pandoc.to_html(file.download, from: "docx")
      when "markdown" then Pandoc.to_html(text_file, from: "commonmark+footnotes")
      when "text" then PlainText.to_html(text_file)
      end
    end

    # A null byte means it isn't text at all, whatever its name says, or is in an encoding we can't read.
    def text_file
      file.download.tap { |content| raise Pandoc::Error.new("unreadable") if content.include?("\0".b) }
    end

    def work_out_the_file_type
      self.file_type ||= FILE_TYPES[file.filename.extension.downcase] if file.attached?
    end

    def file_is_small_enough
      limit = SIZE_LIMITS[file_type]
      return unless limit && file.attached? && file.blob.byte_size > limit

      errors.add(:file, "is too big. The limit for this type is #{limit / 1.megabyte} MB")
    end

    # Deletes the file last, so a conversion that's cut off before this can still run again.
    def finish(result)
      update!(result)
      file.purge
    end
end
