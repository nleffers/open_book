class ModerationMailer < ApplicationMailer
  # What's come in since the last email, at most once a day (ModeratorEmail).
  def news(moderator, reported, appeals)
    @reported = reported
    @appeals = appeals
    @news = [
      ("#{reported} #{"comment".pluralize(reported)} #{reported == 1 ? "has" : "have"} been reported" if reported.positive?),
      ("there #{appeals == 1 ? "is" : "are"} #{appeals} new #{"appeal".pluralize(appeals)}" if appeals.positive?)
    ].compact.join(", and ").upcase_first
    mail to: moderator.email_address, subject: @news
  end
end
