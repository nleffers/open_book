# One place someone is signed in. It ends by itself, counted from when they signed in, however much they use it (decision record 0027).
class Session < ApplicationRecord
  LIFETIME = 30.days
  # Support and moderator accounts.
  STAFF_LIFETIME = 24.hours

  belongs_to :user

  # Deleted every hour (config/recurring.yml). Until then they're already no use, because signing in only looks at the unexpired ones.
  scope :expired, -> { where(created_at: ..LIFETIME.ago).or(where(created_at: ..STAFF_LIFETIME.ago, user: User.staff)) }
  scope :unexpired, -> { where.not(id: expired) }
end
