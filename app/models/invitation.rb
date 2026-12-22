# Asks someone to read a project. It's sent by email, and only the account with that address can accept it.
# Accepting it or cancelling it deletes it, and that stops its link from working.
class Invitation < ApplicationRecord
  LIFETIME = 7.days

  belongs_to :project

  # Signed links that expire, like the ones for resetting a password. Nothing secret is stored.
  generates_token_for :acceptance, expires_in: LIFETIME

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validate :not_the_writer, :not_already_a_reader

  def for?(user)
    user.email_address == email_address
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
