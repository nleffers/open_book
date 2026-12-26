class CommentsChannel < Turbo::StreamsChannel
  def subscribed
    stream_name = verified_stream_name_from_params
    return reject unless stream_name && allowed?(stream_name)

    stream_from stream_name
  end

  private

  def allowed?(stream_name)
    gid, _, audience = stream_name.rpartition(":")
    chapter = GlobalID::Locator.locate(gid, only: Chapter)
    return false unless chapter

    case audience
    when "writer" then chapter.draft.project.writer == current_user
    when "readers" then Chapter.visible_to(current_user).exists?(chapter.id) && current_user.invited_readerships.exists?(project: chapter.draft.project)
    # Everyone on Open Mic's page for it, while it's there.
    when "open_mic" then Posting.visible_to(current_user).exists?(chapter:)
    else false
    end
  end
end
