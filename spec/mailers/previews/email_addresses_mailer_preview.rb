# Preview at http://localhost:3000/rails/mailers/email_addresses_mailer
class EmailAddressesMailerPreview < ActionMailer::Preview
  # Uses the first user in the database, without saving the new address. Its link won't confirm anything.
  def confirm
    EmailAddressesMailer.confirm(User.first!.tap { |user| user.unconfirmed_email_address = "new@example.com" })
  end
end
