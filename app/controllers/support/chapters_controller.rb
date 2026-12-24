class Support::ChaptersController < Support::AllowedAccountController
  def show
    @project = @user.projects.find(params[:project_id])
    @draft = @project.drafts.find_by!(number: params[:draft_number])
    @chapter = @draft.chapters.find_by!(position: params[:position])
    @comments = @chapter.comments.includes(readership: :user, votes: { readership: :user }).order(:created_at)
    @text = @chapter.text
  end
end
