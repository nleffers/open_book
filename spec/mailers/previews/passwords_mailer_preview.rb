# Preview at http://localhost:3000/rails/mailers/passwords_mailer
class PasswordsMailerPreview < ActionMailer::Preview
  # An unsaved user, so the preview works with an empty database. Its link won't reset anything.
  def reset
    PasswordsMailer.reset(User.new(email_address: "reader@example.com", password: "correct horse battery staple"))
  end
end
