# The moderators' daily email (config/recurring.yml): how many comments have been reported since the last one, and how many appeals
# have come in. It's once a day so that a lot of reports is still one email.
module ModeratorEmail
  # What's been dealt with already isn't counted, now or later. Without a moderator, everything waits until there is one.
  def self.deliver
    moderators = User.where(moderator: true)
    reports = Report.where(id: Report.where(emailed_at: nil).ids)
    appeals = Ban.by_moderators.where(id: Ban.by_moderators.where(appeal_emailed_at: nil).where.not(appealed_at: nil).ids)
    return if moderators.none?

    reported = ReportedComment.unclosed.where(id: reports.select(:reported_comment_id)).count
    waiting = appeals.with_appeal_waiting.count
    moderators.each { |moderator| ModerationMailer.news(moderator, reported, waiting).deliver_later } if (reported + waiting).positive?
    reports.update_all(emailed_at: Time.current)
    appeals.update_all(appeal_emailed_at: Time.current)
  end
end
