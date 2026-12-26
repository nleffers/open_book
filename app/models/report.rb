# One person reporting a comment to the moderators. It keeps what the comment said then, since the commenter can edit it.
class Report < ApplicationRecord
  belongs_to :reported_comment, touch: true
  belongs_to :reporter, class_name: "User", optional: true

  normalizes :note, with: ->(note) { note.strip.presence }

  validates :body, presence: true

  # Emails the moderators how many comments have been reported since the last email. Run once a day (config/recurring.yml), so a
  # lot of reports is still one email. Closed ones aren't counted.
  def self.email_moderators
    moderators = User.where(moderator: true)
    reports = where(id: where(emailed_at: nil).ids)
    return if moderators.none? || reports.none?

    count = ReportedComment.unclosed.where(id: reports.select(:reported_comment_id)).count
    moderators.each { |moderator| ModerationMailer.reported_comments(moderator, count).deliver_later } if count.positive?
    reports.update_all(emailed_at: Time.current)
  end
end
