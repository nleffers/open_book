# A comment people have reported, for the moderators (#84). There's one for each comment, however many people report it, and a new
# report opens it again after it's closed. It outlives the comment, its project and the commenter's account.
class ReportedComment < ApplicationRecord
  belongs_to :comment, optional: true
  belongs_to :project, optional: true
  belongs_to :commenter, class_name: "User", optional: true
  has_many :reports, -> { order(:created_at) }
  # Every time a moderator found out who the commenter is. They're never deleted, so they're the log.
  has_many :identity_checks, -> { order(:created_at) }

  scope :unclosed, -> { where(closed_at: nil) }
  # Open ones first, and then whichever was reported or closed last.
  scope :in_order, -> { order(arel_table[:closed_at].desc.nulls_first, updated_at: :desc) }

  def self.for(comment)
    create_with(project: comment.draft.project, commenter: comment.commenter, pseudonym: comment.readership&.pseudonym)
      .find_or_create_by!(comment:)
  end

  # Does nothing if a moderator hasn't dealt with this person's last one yet.
  def add_report(by:, note:)
    return if reported_by?(by)

    transaction do
      update!(closed_at: nil)
      reports.create!(reporter: by, body: comment.body, note:)
    end
  end

  def reported_by?(user)
    !closed? && reports.exists?(reporter: user)
  end

  def closed?
    closed_at?
  end

  def close!
    update!(closed_at: Time.current) unless closed?
  end

  # The commenter's reader record, found by pseudonym because the comment may be gone. The project's writer has none.
  def readership
    project.readerships.find_by(pseudonym:) if project && pseudonym
  end

  # As readers see it.
  def commenter_name
    pseudonym || "Author"
  end

  # Whether the comment can still be seen. A deleted one is only a note, or nothing at all.
  def comment_up?
    comment.present? && !comment.deleted?
  end

  # What it says now, or once it's deleted, what it said when it was last reported.
  def body
    comment_up? ? comment.body : reports.last.body
  end
end
