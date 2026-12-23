class NotificationsMailer < ApplicationMailer
  # Sent a moment after the writer notifies readers. If by then the reader can't see the draft, or has turned emails
  # off, mail isn't called, so nothing is sent.
  def new_chapters(readership, draft, new_draft:)
    return unless readership.wants_emails? && Draft.visible_to(readership.user).exists?(draft.id)

    @draft = draft
    @project = draft.project
    # Not saved: it's only for its message, and the reader may have in-app notifications off.
    @notification = Notification.new(draft:, new_draft:)
    @unsubscribe_url = unsubscribe_url(readership.generate_token_for(:unsubscribe))
    mail to: readership.user.email_address, subject: @notification.message
  end
end
