# Tells a reader, in the bell in the header, that a draft is up or that more of its chapters can be read.
# Readership#notify makes them, and sends the email that says the same.
class Notification < ApplicationRecord
  belongs_to :readership
  belongs_to :draft

  scope :unread, -> { where(read_at: nil) }

  after_create_commit do
    broadcast_replace_later_to readership.user, :notifications, target: "notification_bell", partial: "notifications/bell", locals: { user: readership.user }
  end

  def message
    if new_draft?
      "Draft #{draft.number} of #{draft.project.title} is up"
    else
      "New chapters in #{draft.project.title}, draft #{draft.number}"
    end
  end

  def read!
    update!(read_at: Time.current) unless read_at
  end
end
