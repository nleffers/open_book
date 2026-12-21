class InvitationsMailer < ApplicationMailer
  def invite(invitation)
    @invitation = invitation
    @project = invitation.project
    # Never the writer's email address: readers don't see it (decision record 0006).
    @inviter = @project.writer.pen_name_or_name
    mail to: invitation.email_address, subject: "#{@inviter} invited you to read #{@project.title}"
  end
end
