# Support asking to see everything in a user's account. The user allows it or dismisses it. Allowing it lets every support
# account see the account, read only, for DURATION. Nothing is deleted, so these are the log of every grant.
class AccessRequest < ApplicationRecord
  DURATION = 24.hours

  belongs_to :user, optional: true
  belongs_to :support_user, class_name: "User", optional: true

  scope :pending, -> { where(allowed_at: nil, dismissed_at: nil) }
  scope :active, -> { where(allowed_at: DURATION.ago..) }

  def allow!
    update!(allowed_at: Time.current)
  end

  def dismiss!
    update!(dismissed_at: Time.current)
  end

  def expires_at
    allowed_at + DURATION if allowed_at
  end
end
