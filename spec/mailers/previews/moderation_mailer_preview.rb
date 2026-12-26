# Preview at http://localhost:3000/rails/mailers/moderation_mailer
class ModerationMailerPreview < ActionMailer::Preview
  def reported_comments
    ModerationMailer.reported_comments(User.first!, 3)
  end
end
