class ChaptersController < ApplicationController
  def show
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
    # The text stays off the page until the reading page is built (#20).
    @chapter = @draft.chapters.visible_to(Current.user).without_text.find_by!(position: params[:position])
  end
end
