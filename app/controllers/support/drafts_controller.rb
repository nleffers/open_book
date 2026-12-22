class Support::DraftsController < Support::AllowedAccountController
  def show
    @project = @user.projects.find(params[:project_id])
    @draft = @project.drafts.find_by!(number: params[:number])
    @chapters = @draft.chapters.without_text.includes(:posting)
  end
end
