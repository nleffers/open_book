# Preview at http://localhost:3000/rails/mailers/notifications_mailer
class NotificationsMailerPreview < ActionMailer::Preview
  # Uses the first notification in the database, since the email needs a reader who can see the draft.
  def new_chapters
    notification = Notification.first!
    NotificationsMailer.new_chapters(notification.readership, notification.draft, new_draft: notification.new_draft)
  end

  # Uses the first unread comment.
  def unread_comments
    NotificationsMailer.unread_comments(Comment.unread.first!.draft)
  end
end
