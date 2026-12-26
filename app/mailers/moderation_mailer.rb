class ModerationMailer < ApplicationMailer
  # How many comments were reported since the last email. At most once a day (Report.email_moderators).
  def reported_comments(moderator, count)
    @reported = "#{count} #{"comment".pluralize(count)} #{count == 1 ? "has" : "have"} been reported"
    mail to: moderator.email_address, subject: @reported
  end
end
