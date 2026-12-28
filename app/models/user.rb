class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :projects, foreign_key: :writer_id, inverse_of: :writer, dependent: :destroy
  has_many :series, foreign_key: :writer_id, inverse_of: :writer, dependent: :destroy
  # When an account is deleted, its readerships stay without it, so the reader's comments can too.
  before_destroy { readerships.current.each(&:remove!) }
  # Bans stay on the address too, or signing up again with it would get around them.
  before_destroy { Ban.current.where(readership: readerships).or(Ban.current.where(user: self)).update_all(email_address_digest:) }
  has_many :readerships, dependent: :nullify
  # Readers by invite. A reader who only came from Open Mic can't open the project.
  has_many :invited_readerships, -> { invited }, class_name: "Readership"
  # Only from projects they still read.
  has_many :notifications, -> { where(draft: Draft.where(project: Project.not_hidden)) }, through: :invited_readerships
  # Other writers' projects that this user can read now.
  has_many :reading, -> { not_hidden }, through: :invited_readerships, source: :project
  # From the whole app. Bans from a project belong to its reader records.
  has_many :bans, dependent: :nullify
  has_many :chapter_reads, dependent: :delete_all
  has_many :tickets, dependent: :nullify
  # Support asking to see this account, and its answers. They stay when the account is deleted, as the log (#29).
  has_many :access_requests, -> { order(:created_at) }, dependent: :nullify
  has_many :requested_accesses, class_name: "AccessRequest", foreign_key: :support_user_id, inverse_of: :support_user, dependent: :nullify
  # Their comments that were reported, the reports they made, and as a moderator, who they found out about. All of it stays when the
  # account is deleted, without them.
  has_many :reported_comments, foreign_key: :commenter_id, inverse_of: :commenter, dependent: :nullify
  has_many :reports, foreign_key: :reporter_id, inverse_of: :reporter, dependent: :nullify
  has_many :identity_checks, foreign_key: :moderator_id, inverse_of: :moderator, dependent: :nullify

  scope :staff, -> { where(support: true).or(where(moderator: true)) }
  scope :banned, -> { where(id: Ban.current.from_app.where.not(user_id: nil).select(:user_id)) }

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :unconfirmed_email_address, with: ->(e) { e.strip.downcase.presence }
  normalizes :name, :pen_name, with: ->(value) { value.strip.presence }

  # What the layout's color-scheme tag says: whichever the device is set to, always light, or always dark.
  COLOR_SCHEMES = [ "light dark", "light", "dark" ]
  validates :color_scheme, inclusion: { in: COLOR_SCHEMES }

  # application.css says how big each one is.
  TEXT_SIZES = %w[ small normal large ]
  validates :text_size, inclusion: { in: TEXT_SIZES }

  encrypts :otp_secret

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validate :email_address_is_not_banned, if: :email_address_changed?

  # A new address waits here until it's confirmed from the link sent to it (decision record 0014). The link stops working
  # after 7 days, once it's used, or if the new address or the password changes. The password's part of the link is the end
  # of its salt, as in Rails' own password reset links.
  validates :unconfirmed_email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validate :unconfirmed_email_address_is_free, if: :unconfirmed_email_address_changed?
  generates_token_for(:email_confirmation, expires_in: 7.days) { [ unconfirmed_email_address, password_salt.last(10) ] }

  # Nobody can sign in until the address they signed up with is confirmed, from a link like that one (decision record 0022).
  generates_token_for(:registration_confirmation, expires_in: 7.days) { [ email_address_confirmed_at, password_salt.last(10) ] }

  # Passwords follow NIST SP 800-63B-4 for passwords used on their own: at least 15 characters, no
  # rules about character types, and none found in known breaches. The breach check asks Pwned
  # Passwords, sending only the first 5 characters of the password's SHA-1 hash. If it can't be
  # reached, the password is accepted (decision record 0004). has_secure_password already rejects
  # passwords over 72 bytes, bcrypt's limit. allow_nil skips both checks when the password isn't
  # being set.
  validates :password, length: { minimum: 15 }, allow_nil: true
  validates :password, allow_nil: true,
    not_pwned: { on_error: :valid, message: "has appeared in a known data breach, so choose a different one" }

  # The account "Try the demo" signs in as, from db/seeds.rb (#31). Nil if the seeds haven't been run.
  def self.demo_writer
    find_by(email_address: "demo@example.com", demo: true)
  end

  # What their projects and postings show. Without a pen name, their name is their pen name.
  def pen_name_or_name
    pen_name || name
  end

  # Invites this user can accept, so none to a project that's hidden or they're banned from. The demo has none, because everyone who
  # tries it shares the account, so any writer could put a title in front of them.
  def invitations
    demo? ? Invitation.none : Invitation.unexpired.not_hidden.where(email_address:).where.not(project: projects_banned_from)
  end

  # From the whole app.
  def banned?
    bans.current.exists?
  end

  def can_be_banned?
    !demo? && !staff?
  end

  # Replaces every page they have open, then ends its live updates. Their sessions have to be gone first, or it would connect again.
  # Disconnecting waits a few seconds, because it can overtake the new page and leave them on the old one.
  def close_pages
    broadcast_update_to self, :notifications, targets: "main", renderable: Bans::SignedOutComponent.new
    DisconnectJob.set(wait: 5.seconds).perform_later(self)
  end

  def projects_banned_from
    Project.where(id: Ban.current.on(self).select("readerships.project_id"))
  end

  def banned_from?(project)
    projects_banned_from.exists?(project.id)
  end

  # Appeals against this writer's own bans that they haven't answered, for the bell.
  def appeals_waiting
    Ban.by_writers.with_appeal_waiting.joins(:readership).where(readerships: { project: projects })
  end

  # Stands for their address without saying what it is, to recognize it once the account is gone. It needs the app's secret key, so
  # nobody can work out whose it is from the database alone.
  def self.digest_email_address(email_address)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("email address digest"), email_address)
  end

  def email_address_digest
    self.class.digest_email_address(email_address)
  end

  # This writer's drafts with comments they haven't read, for the bell. None if they've turned off notifications in the app.
  def drafts_with_unread_comments
    return Draft.none unless in_app_notifications?

    Draft.where(project: projects, id: Chapter.where(id: Comment.unread.select(:chapter_id)).select(:draft_id))
  end

  # Marks these read. The demo's always stay unread, so everyone who tries it sees them. update_all leaves updated_at alone, or
  # they'd say "(edited)".
  def read_comments(comments)
    return if demo?

    update_bell if comments.unread.update_all(read_at: Time.current).positive?
  end

  # Shows the new count in the header of any page they have open.
  def update_bell
    broadcast_replace_later_to self, :notifications, target: "notification_bell", renderable: Notifications::BellComponent.render_later(user: self)
  end

  # False if another account has taken the address since.
  def confirm_email_address
    update(email_address: unconfirmed_email_address, unconfirmed_email_address: nil)
  end

  # A support or moderator account, which only has its own pages. Both are set from the server console.
  def staff?
    support? || moderator?
  end

  # A staff account also needs a code from an authenticator app to sign in (decision record 0026). The app and this work out the same
  # codes from a secret they share. This is how the app is given it, as a link or a QR code.
  def otp_uri(secret)
    ROTP::TOTP.new(secret, issuer: "Open Book").provisioning_uri(email_address)
  end

  # Whether the code is right. Each one only works once, and until 30 seconds after the app stops showing it. A right one saves a new
  # secret. The lock stops two requests from using the same code.
  def use_otp(code, secret: otp_secret)
    with_lock do
      used_at = ROTP::TOTP.new(secret).verify(code.to_s.delete(" "), drift_behind: 30, after: otp_used_at)
      used_at.present? && update!(otp_secret: secret, otp_used_at: Time.zone.at(used_at))
    end
  end

  # For the server's console, when someone loses their app. They're signed out, and set up a new one the next time they sign in.
  def reset_second_step
    update!(otp_secret: nil)
    sessions.destroy_all
  end

  # Whether support can see this account now: the user allowed it less than AccessRequest::DURATION ago.
  def support_can_see?
    access_requests.active.exists?
  end

  # Open Book is for adults only. Signing up requires ticking "I'm 18 or older", and the time it
  # was ticked is kept. Without the tick no time is set, so even a save that skips validations is
  # refused, by the column's NOT NULL.
  validates :adult_confirmation, acceptance: { allow_nil: false, message: "is required: Open Book is only for people 18 or older" }, on: :create
  before_create -> { self.adult_confirmed_at = Time.current }, if: -> { adult_confirmation.in?([ "1", true ]) }

  private
    def unconfirmed_email_address_is_free
      errors.add(:unconfirmed_email_address, :taken) if User.exists?(email_address: unconfirmed_email_address)
      errors.add(:unconfirmed_email_address, "can't be used") if address_banned?(unconfirmed_email_address)
    end

    # From an account that was banned and then deleted. While the account is there, its address is taken.
    def email_address_is_not_banned
      errors.add(:email_address, "can't be used") if address_banned?(email_address)
    end

    def address_banned?(address)
      address.present? && Ban.current.from_app.exists?(email_address_digest: self.class.digest_email_address(address))
    end
end
