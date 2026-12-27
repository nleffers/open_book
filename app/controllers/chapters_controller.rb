class ChaptersController < ApplicationController
  def show
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
    chapters = @draft.chapters.visible_to(Current.user)
    @chapter = chapters.find_by!(position: params[:position])

    @chapters = chapters.without_text.to_a
    @previous = @chapters.reverse.find { |chapter| chapter.position < @chapter.position }
    @next = @chapters.find { |chapter| chapter.position > @chapter.position }

    @whats_new = @draft.whats_new[@chapter.id]
    @earlier_draft = @draft.earlier_draft if @whats_new

    # The writer has no readership, so their own visits aren't recorded.
    @readership = Current.user.invited_readerships.find_by(project: @project)
    Current.user.chapter_reads.find_or_create_by!(chapter: @chapter) if @readership

    @comments = @chapter.comments.includes(readership: :user, votes: { readership: :user }).order(:created_at)
  end
end
