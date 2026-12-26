# Finds the chapter whose comments a request is about: a private one, or one on Open Mic (posting_id).
module CommentedChapter
  extend ActiveSupport::Concern

  included do
    before_action :set_chapter
  end

  private
    def set_chapter
      if params[:posting_id]
        @posting = Posting.visible_to(Current.user).find(params[:posting_id])
        @chapter = @posting.chapter
      else
        @project = Project.visible_to(Current.user).find(params[:project_id])
        @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:draft_number])
        @chapter = @draft.chapters.visible_to(Current.user).find_by!(position: params[:chapter_position])
      end
    end

    # Who they comment and vote as. The writer has no readership.
    def set_readership
      @readership = @posting ? @posting.readership_for(Current.user) : Current.user.invited_readerships.find_by(project: @project)
    end
end
