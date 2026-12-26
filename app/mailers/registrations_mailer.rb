class RegistrationsMailer < ApplicationMailer
  # To the address someone signed up with, to show that it's theirs.
  def confirm(user)
    @url = registration_confirmation_url(user.generate_token_for(:registration_confirmation))
    mail to: user.email_address, subject: "Confirm your email address"
  end
end
