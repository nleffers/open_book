# Someone banned (#73). With a readership, it's from that project, by the pseudonym they had there. Without one, it's from the whole
# app, and has a user.
#
# The project's writer made it, or if it has a reported comment, a moderator did, and whichever it was can lift it and answers the
# appeal. Only moderators ban from the app. A lifted one keeps its record.
#
# Two project bans can be on the same person without the writer knowing, since someone can have had more than one pseudonym. Nothing may
# tell the writer, or they'd find out who an Open Mic reader is.
class Ban < ApplicationRecord
  APPEAL_PERIOD = 30.days
  # How long someone's projects stay after their appeal is turned down, so a mistake can be undone by lifting the ban.
  GRACE_PERIOD = 1.day

  belongs_to :readership, optional: true
  belongs_to :user, optional: true
  belongs_to :reported_comment, optional: true
  has_one :project, through: :readership

  # For the link in the email about the ban. It never expires, because the page also says how the appeal went.
  generates_token_for :appeal

  scope :current, -> { where(lifted_at: nil) }
  scope :by_writers, -> { where(reported_comment_id: nil) }
  scope :by_moderators, -> { where.not(reported_comment_id: nil) }
  scope :from_app, -> { where(readership_id: nil) }
  # From the app, with nothing left to wait for, so their projects can go. While an appeal waits, they can't.
  scope :over, -> {
    current.from_app.where(turned_down_at: ..GRACE_PERIOD.ago)
      .or(current.from_app.where(appealed_at: nil, created_at: ..APPEAL_PERIOD.ago))
  }
  scope :with_appeal_waiting, -> { current.where.not(appealed_at: nil).where(turned_down_at: nil) }
  # Those with an appeal to answer, and then the rest, newest first in both.
  scope :appeals_first, -> {
    order(Arel.sql("bans.lifted_at IS NULL AND bans.turned_down_at IS NULL AND bans.appealed_at IS NOT NULL DESC"), id: :desc)
  }
  # Project bans on this account, or on a deleted one that had the same address.
  scope :on, ->(user) {
    joins(:readership).where(readerships: { user_id: user.id })
      .or(joins(:readership).where(email_address_digest: user.email_address_digest))
  }

  normalizes :reason, :appeal, with: ->(text) { text.strip.presence }

  validates :reason, presence: true
  validates :appeal, presence: true, if: :appealed_at
  validate :can_be_banned, on: :create

  after_create :end_access
  after_create_commit :tell_them

  # Deletes the projects of everyone whose ban from the app is over. Run once a day (config/recurring.yml).
  def self.delete_projects
    over.where(user_id: Project.select(:writer_id)).find_each { |ban| DeleteBannedProjectsJob.perform_later(ban) }
  end

  def from_app?
    !readership_id?
  end

  # What they're banned from.
  def from
    from_app? ? "Open Book" : project.title
  end

  # Nil once their account is deleted.
  def person
    from_app? ? user : readership.user
  end

  # What whoever made it knows them by.
  def pseudonym
    from_app? ? reported_comment.commenter_name : readership.pseudonym
  end

  def by_moderator?
    reported_comment_id?
  end

  def current?
    !lifted_at?
  end

  def appeal_until
    created_at + APPEAL_PERIOD
  end

  # Their projects, if this is hiding them.
  def hidden_projects
    from_app? && current? && user ? user.projects : Project.none
  end

  # When their projects can be deleted, if they were banned from the app. Nil while an appeal waits.
  def projects_kept_until
    if turned_down_at?
      turned_down_at + GRACE_PERIOD
    elsif !appealed_at?
      appeal_until
    end
  end

  # Once, and in time.
  def can_be_appealed?
    current? && !appealed_at? && appeal_until.future?
  end

  def appeal_waiting?
    current? && appealed_at? && !turned_down_at?
  end

  # False if it was left blank.
  def send_appeal(text)
    update(appeal: text, appealed_at: Time.current).tap { |sent| update_the_writers_bell if sent }
  end

  def turn_down!
    return unless appeal_waiting?

    update!(turned_down_at: Time.current)
    tell_them_the_answer
  end

  def lift!
    return unless current?

    update!(lifted_at: Time.current, email_address_digest: nil)
    tell_them_the_answer
  end

  private
    def can_be_banned
      if readership
        errors.add(:base, "#{pseudonym} is already banned") if others_like_it.current.exists?
      elsif !user&.can_be_banned? || !reported_comment
        errors.add(:base, "This account can't be banned")
      elsif user.banned?
        errors.add(:base, "They're already banned")
      end
    end

    # By the same people. A writer's ban and a moderator's can both be on someone, so lifting one leaves the other.
    def others_like_it
      by_moderator? ? readership.bans.by_moderators : readership.bans.by_writers
    end

    # Banned from the app, they keep their reader records, so lifting it gives everything back. A project's ban ends the one they
    # have there, which may be under another pseudonym by now.
    def end_access
      if from_app?
        user.sessions.destroy_all
        # Confirming a new address would free the banned one, to sign up with again.
        user.update_columns(unconfirmed_email_address: nil)
      elsif person
        @ended = readership.project.readerships.current.find_by(user: person)
        @ended&.remove!
      end
    end

    def tell_them
      if from_app?
        user.close_pages
        HideProjectsJob.perform_later(user)
      else
        @ended&.broadcast_ban
      end
      BansMailer.banned(self).deliver_later
    end

    def tell_them_the_answer
      BansMailer.answered(self).deliver_later
      update_the_writers_bell
    end

    def update_the_writers_bell
      project.writer.update_bell unless by_moderator?
    end
end
