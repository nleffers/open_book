# To someone who's banned, from a project or the whole app. These always go out, whatever they've chosen for notifications. They never
# name a project's writer, who may have shared it on Open Mic as Anonymous. Nothing is sent once the account is deleted.
class BansMailer < ApplicationMailer
  def banned(ban)
    send_about ban, "You've been banned from #{ban.from}"
  end

  # The ban was lifted, or the appeal was turned down.
  def answered(ban)
    # Another ban may still be on them, such as one from a moderator.
    @still_banned = ban.person && (ban.person.banned? || (!ban.from_app? && ban.person.banned_from?(ban.project)))
    send_about ban, ban.current? ? "Your appeal about #{ban.from} was turned down" : "Your ban from #{ban.from} was lifted"
  end

  private
    def send_about(ban, subject)
      return unless ban.person

      @ban = ban
      @has_projects = ban.from_app? && ban.person.projects.exists?
      @by = ban.by_moderator? ? "a moderator" : "its writer"
      @url = appeal_url(ban.generate_token_for(:appeal))
      mail to: ban.person.email_address, subject:
    end
end
