# Someone banned from a project, by the pseudonym they had there (#73). The project's writer made it, or if it has a reported
# comment, a moderator did, and whichever it was can lift it and answers the appeal. A lifted one keeps its record.
#
# Two bans can be on the same person without the writer knowing, since someone can have had more than one pseudonym. Nothing may
# tell the writer, or they'd find out who an Open Mic reader is.
class Ban < ApplicationRecord
  APPEAL_PERIOD = 30.days

  belongs_to :readership
  belongs_to :reported_comment, optional: true
  has_one :project, through: :readership

  # For the link in the email about the ban. It never expires, because the page also says how the appeal went.
  generates_token_for :appeal

  scope :current, -> { where(lifted_at: nil) }
  scope :by_writers, -> { where(reported_comment_id: nil) }
  scope :by_moderators, -> { where.not(reported_comment_id: nil) }
  scope :with_appeal_waiting, -> { current.where.not(appealed_at: nil).where(turned_down_at: nil) }
  # Those with an appeal to answer, and then the rest, newest first in both.
  scope :appeals_first, -> {
    order(Arel.sql("bans.lifted_at IS NULL AND bans.turned_down_at IS NULL AND bans.appealed_at IS NOT NULL DESC"), id: :desc)
  }
  # Those on this account, or on a deleted one that had the same address.
  scope :on, ->(user) {
    joins(:readership).where(readerships: { user_id: user.id })
      .or(joins(:readership).where(email_address_digest: user.email_address_digest))
  }

  normalizes :reason, :appeal, with: ->(text) { text.strip.presence }

  validates :reason, presence: true
  validates :appeal, presence: true, if: :appealed_at
  validate :not_already_banned, on: :create

  after_create :end_access
  after_create_commit :tell_them

  def by_moderator?
    reported_comment_id?
  end

  def current?
    !lifted_at?
  end

  def appeal_until
    created_at + APPEAL_PERIOD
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
    # By the same people, that is. A writer's ban and a moderator's can both be on someone, so lifting one leaves the other.
    def not_already_banned
      return unless readership

      others = by_moderator? ? readership.bans.by_moderators : readership.bans.by_writers
      errors.add(:base, "#{readership.pseudonym} is already banned") if others.current.exists?
    end

    # They may be reading under another pseudonym now.
    def end_access
      @ended = readership.project.readerships.current.find_by(user: readership.user) if readership.user
      @ended&.remove!
    end

    def tell_them
      @ended&.broadcast_ban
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
