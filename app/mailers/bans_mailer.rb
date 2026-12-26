# To someone who's banned. These always go out, whatever they've chosen for notifications. They never name the project's writer,
# who may have shared it on Open Mic as Anonymous. Nothing is sent once the account is deleted.
class BansMailer < ApplicationMailer
  def banned(ban)
    send_about ban, "You've been banned from #{ban.project.title}"
  end

  # The ban was lifted, or the appeal was turned down.
  def answered(ban)
    # Another ban may still be on them, such as one from a moderator.
    @still_banned = ban.readership.user&.banned_from?(ban.project)
    send_about ban, ban.current? ? "Your appeal about #{ban.project.title} was turned down" : "Your ban from #{ban.project.title} was lifted"
  end

  private
    def send_about(ban, subject)
      return unless ban.readership.user

      @ban = ban
      @title = ban.project.title
      @by = ban.by_moderator? ? "a moderator" : "its writer"
      @url = appeal_url(ban.generate_token_for(:appeal))
      mail to: ban.readership.user.email_address, subject:
    end
end
