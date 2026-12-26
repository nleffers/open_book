# Preview at http://localhost:3000/rails/mailers/bans_mailer. Uses the last ban in the database, as it is now.
class BansMailerPreview < ActionMailer::Preview
  def banned
    BansMailer.banned(Ban.last!)
  end

  def answered
    BansMailer.answered(Ban.last!)
  end
end
