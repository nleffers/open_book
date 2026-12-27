module BansHelper
  # Who reads an appeal, as the person banned sees it.
  def appeal_readers(ban)
    ban.by_moderator? ? "Open Book's moderators" : "its writer"
  end

  # What's happened to it since, for the list of moderators' bans.
  def ban_status(ban)
    if ban.appeal_waiting?
      "appeal waiting"
    elsif !ban.current?
      "lifted"
    elsif ban.turned_down_at?
      "appeal turned down"
    end
  end
end
