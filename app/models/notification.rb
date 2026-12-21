# Tells a reader that a draft is up, or that more of its chapters can be read. It shows in the bell in the header,
# and goes out by email too, unless the reader has turned emails off for the project.
class Notification < ApplicationRecord
  belongs_to :readership
  belongs_to :draft

  scope :unread, -> { where(read_at: nil) }

  after_create_commit do
    broadcast_replace_later_to readership.user, :notifications, target: "notification_bell", partial: "notifications/bell", locals: { user: readership.user }
    NotificationsMailer.new_chapters(self).deliver_later if readership.emails?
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
