# Asks someone to read a project. It's sent by email, and shown in the app to the account with that address, which is the
# only one that can accept it. Accepting, declining or cancelling it deletes it, and that stops its link from working.
class Invitation < ApplicationRecord
  LIFETIME = 7.days

  belongs_to :project

  # Signed links that expire, like the ones for resetting a password. Nothing secret is stored.
  generates_token_for :acceptance, expires_in: LIFETIME

  # Sending one again changes its updated_at.
  scope :unexpired, -> { where(updated_at: LIFETIME.ago..) }

  # Not to a project that's hidden because its writer is banned.
  scope :not_hidden, -> { where(project: Project.not_hidden) }

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validate :not_the_writer, :not_already_a_reader

  # Sent, sent again, or gone: the bell of the person it's for counts it.
  after_commit { User.find_by(email_address:)&.update_bell }

  def expired?
    updated_at < LIFETIME.ago
  end

  def message
    "#{project.writer.pen_name_or_name} invited you to read #{project.title}"
  end

  def for?(user)
    user.email_address == email_address
  end

  # Someone who's banned from the project can't. Only they find out: the writer's invite just isn't accepted.
  def acceptable_by?(user)
    for?(user) && !user.banned_from?(project)
  end

  # Makes the user a reader, with a new pseudonym, and deletes the invite. A reader from Open Mic keeps theirs.
  def accept(user)
    transaction do
      readership = project.readerships.current.find_by(user:) || project.readerships.build(user:)
      readership.update!(open_mic: false)
      destroy!
      readership
    end
  end

  private
    def not_the_writer
      errors.add(:base, "That's your own email address") if project&.writer&.email_address == email_address
    end

    def not_already_a_reader
      return unless project

      errors.add(:base, "They're already a reader of this project") if project.reading_users.exists?(email_address:)
    end
end
