# The writer opening a highlight on a chapter, which marks its comments read. passage_controller.js sends their ids.
class ReadCommentsController < ApplicationController
  def update
    project = Current.user.projects.find(params[:project_id])
    draft = project.drafts.find_by!(number: params[:draft_number])
    chapter = draft.chapters.without_text.find_by!(position: params[:chapter_position])
    Current.user.read_comments(chapter.comments.where(id: params.expect(comment_ids: [])))
    head :no_content
  end
end
