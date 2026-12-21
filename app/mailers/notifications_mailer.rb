class NotificationsMailer < ApplicationMailer
  # Sent a moment after the notification is made. If by then the reader can't see the draft, or has turned emails off,
  # mail isn't called, so nothing is sent.
  def new_chapters(notification)
    @notification = notification
    @draft = notification.draft
    @project = @draft.project
    readership = notification.readership
    return unless readership.emails? && readership.user && Draft.visible_to(readership.user).exists?(@draft.id)

    @unsubscribe_url = unsubscribe_url(readership.generate_token_for(:unsubscribe))
    mail to: readership.user.email_address, subject: notification.message
  end
end
