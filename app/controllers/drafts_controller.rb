class DraftsController < ApplicationController
  def show
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:number])
    @chapters = @draft.chapters.visible_to(Current.user).without_text.includes(:posting)
    @read_chapter_ids = Current.user.chapter_reads.where(chapter: @draft.chapters).pluck(:chapter_id)
  end

  # The writer chooses which chapters readers can see.
  def update
    project = Current.user.projects.find(params[:project_id])
    draft = project.drafts.find_by!(number: params[:number])
    draft_was_up = draft.chapters.viewable.exists?
    newly_viewable = draft.make_viewable_only(params.expect(draft: { viewable_chapter_ids: [] })[:viewable_chapter_ids].map(&:to_i))
    # The draft page then offers to tell readers. A draft readers couldn't see at all before is a new draft to them.
    flash[:notify_readers] = draft_was_up ? "new_chapters" : "new_draft" if newly_viewable.any? && project.readerships.invited.exists?
    redirect_to project_draft_path(project, draft.number), notice: "Saved which chapters readers can see."
  end
end
