# Preview at http://localhost:3000/rails/mailers/registrations_mailer. Uses the first user in the database.
class RegistrationsMailerPreview < ActionMailer::Preview
  def confirm
    RegistrationsMailer.confirm(User.first!)
  end
end
