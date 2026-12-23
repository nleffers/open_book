class EmailAddressesMailer < ApplicationMailer
  # To the new address, to show that its owner can read it.
  def confirm(user)
    @user = user
    @url = email_confirmation_url(user.generate_token_for(:email_confirmation))
    mail to: user.unconfirmed_email_address, subject: "Confirm your new email address"
  end
end
