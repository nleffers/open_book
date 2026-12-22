# Preview at http://localhost:3000/rails/mailers/invitations_mailer
class InvitationsMailerPreview < ActionMailer::Preview
  # Unsaved records, so the preview works with an empty database. Its link won't work.
  def invite
    project = Project.new(title: "The Lighthouse", writer: User.new(name: "Ada Keeper", pen_name: "A. Keeper"))
    InvitationsMailer.invite(Invitation.new(project:, email_address: "reader@example.com"))
  end
end
