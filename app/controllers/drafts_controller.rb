class DraftsController < ApplicationController
  def show
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:number])
    @chapters = @draft.chapters.visible_to(Current.user).without_text
    @read_chapter_ids = Current.user.chapter_reads.where(chapter: @draft.chapters).pluck(:chapter_id)
  end

  # The writer chooses which chapters readers can see.
  def update
    project = Current.user.projects.find(params[:project_id])
    draft = project.drafts.find_by!(number: params[:number])
    draft.make_viewable_only(params.expect(draft: { viewable_chapter_ids: [] })[:viewable_chapter_ids].map(&:to_i))
    redirect_to project_draft_path(project, draft.number), notice: "Saved which chapters readers can see."
  end
end
