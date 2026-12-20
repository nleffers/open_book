# Saves the chapters, once the writer has reviewed how their upload splits.
class SplitsController < ApplicationController
  def create
    @project = Current.user.projects.find(params[:project_id])
    @upload = @project.uploads.converted.find(params[:upload_id])
    @split = Split.new(upload: @upload, **split_params)

    if @split.save
      redirect_to project_draft_path(@project, @split.draft.number), notice: "Chapters saved. Readers can't see them until you tick them."
    else
      render "uploads/show", status: :unprocessable_content
    end
  end

  private
    def split_params
      params.expect(split: [ :way, :front, :destination, kept: [] ]).to_h.symbolize_keys
    end
end
