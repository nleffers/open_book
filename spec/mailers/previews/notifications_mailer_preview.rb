# Preview at http://localhost:3000/rails/mailers/notifications_mailer
class NotificationsMailerPreview < ActionMailer::Preview
  # Uses the first notification in the database, since the email needs a reader who can see the draft.
  def new_chapters
    NotificationsMailer.new_chapters(Notification.first!)
  end
end
