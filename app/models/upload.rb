# A manuscript file on its way to becoming chapters. The file is deleted as soon as it's converted, or
# fails to be. The HTML stays until it's split into chapters (#19).
class Upload < ApplicationRecord
  FAILURES = {
    "unreadable" => "We couldn't read that file. It may be damaged, or not the type its name says it is.",
    "too_long" => "That file took too long to convert. Try uploading fewer chapters at a time.",
    "too_big" => "That file needs more memory than we have. Try uploading fewer chapters at a time.",
    "unexpected" => "Something went wrong while converting that file. Please upload it again."
  }

  belongs_to :project
  has_one_attached :file

  enum :status, %w[ waiting converting converted failed ].index_by(&:itself)
  enum :file_type, %w[ docx markdown text ].index_by(&:itself), validate: true

  encrypts :html
  normalizes :html, with: ->(html) { ManuscriptHtml.sanitize(html, keep_links: true) }

  # Anything still here after this long was cut off: converting takes a minute at most.
  scope :left_behind, -> { joins(:file_attachment).where(updated_at: ..30.minutes.ago) }

  validates :file, presence: true, on: :create

  # The file's own name could give away the title, and this table isn't encrypted.
  before_create { file.blob.filename = "manuscript" }
  # Has to come after has_one_attached, which saves the file in the same kind of callback.
  after_create_commit { ConvertUploadJob.perform_later(self) }

  def self.clear_left_behind
    left_behind.find_each { |upload| upload.unfinished? ? upload.fail_with("unexpected") : upload.file.purge }
  end

  def unfinished?
    waiting? || converting?
  end

  def convert
    converting!
    finish status: :converted, html: converted_file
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
      when "markdown" then Pandoc.to_html(file.download, from: "commonmark+footnotes")
      when "text" then PlainText.to_html(file.download)
      end
    end

    # Deletes the file last, so a conversion that's cut off before this can still run again.
    def finish(result)
      update!(result)
      file.purge
    end
end
