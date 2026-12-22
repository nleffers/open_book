# A problem someone reported, for support. It keeps the address to answer at: the account's, or the one given by
# someone who wasn't signed in. So it still has one if the account is deleted.
class Ticket < ApplicationRecord
  belongs_to :user, optional: true

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  validates :body, presence: true
  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  before_validation { self.email_address = user.email_address if user }

  def closed?
    closed_at.present?
  end

  def close!
    update!(closed_at: Time.current) unless closed?
  end
end
