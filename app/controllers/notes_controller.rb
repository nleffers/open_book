# The writer's notes on a draft, which readers see on the draft's page. They can be changed at any time, even after
# readers can see the draft.
class NotesController < ApplicationController
  before_action :set_own_draft

  def edit
  end

  def update
    @draft.update!(params.expect(draft: [ :notes ]))
    redirect_to project_draft_path(@project, @draft.number), notice: "Saved the notes."
  end

  private
    def set_own_draft
      @project = Current.user.projects.find(params[:project_id])
      @draft = @project.drafts.find_by!(number: params[:draft_number])
    end
end
