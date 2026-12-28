# Lets a user read someone else's project, under a pseudonym made for that project. Removing a reader,
# or a reader leaving, keeps the record, so their comments can stay. Adding them back makes a new one, with a new pseudonym.
# It also outlives the user's account, with no user.
#
# A reader from Open Mic (open_mic) gets one when they open a chapter there, for their pseudonym. It lets them read
# nothing more than Open Mic does. If they're invited later, accepting turns it into an invited one.
class Readership < ApplicationRecord
  belongs_to :project
  belongs_to :user, optional: true
  has_many :comments, dependent: :destroy
  has_many :votes, dependent: :delete_all
  has_many :notifications, dependent: :delete_all
  has_many :bans, dependent: :delete_all

  # For the link in notification emails that turns them off. It never expires, so old emails keep working.
  generates_token_for :unsubscribe

  scope :current, -> { where(removed_at: nil) }
  scope :invited, -> { current.where(open_mic: false) }

  attr_readonly :pseudonym

  validates :user, presence: true, on: :create
  validate :user_is_not_the_writer, :user_is_not_already_a_reader, on: :create
  before_create { self.pseudonym = Pseudonym.pick(except: project.readerships.pluck(:pseudonym)) }

  def remove!
    update!(removed_at: Time.current)
  end

  # Takes a removed reader off any of the project's pages they have open. Everything under the header is replaced, and with it
  # the page's other live updates.
  def broadcast_removal
    broadcast_update_to self, targets: "main", renderable: Readerships::RemovedComponent.new(readership: self)
  end

  # The same for someone who's been banned, whose Open Mic pages go too.
  def broadcast_ban
    broadcast_removal
    broadcast_update_to self, :bans, targets: "main", renderable: Readerships::RemovedComponent.new(readership: self)
  end

  # Emails can be turned off for this project, or for every project in the user's profile.
  def wants_emails?
    emails? && user.present? && user.email_notifications? && !user.banned?
  end

  def wants_notifications?
    wants_emails? || user.in_app_notifications?
  end

  # In the app, by email, or both, as the reader has chosen.
  def notify(draft:, new_draft:)
    notifications.create!(draft:, new_draft:) if user.in_app_notifications?
    NotificationsMailer.new_chapters(self, draft, new_draft:).deliver_later if wants_emails?
  end

  private
    def user_is_not_the_writer
      errors.add(:base, "You're the writer of this project") if user && project&.writer == user
    end

    def user_is_not_already_a_reader
      errors.add(:base, "They're already a reader of this project") if user && self.class.current.exists?(project: project, user: user)
    end
end
