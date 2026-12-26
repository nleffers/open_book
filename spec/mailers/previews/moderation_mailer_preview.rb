# Preview at http://localhost:3000/rails/mailers/moderation_mailer
class ModerationMailerPreview < ActionMailer::Preview
  def news
    ModerationMailer.news(User.first!, 3, 1)
  end
end
