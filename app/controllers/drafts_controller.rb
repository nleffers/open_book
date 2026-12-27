class DraftsController < ApplicationController
  before_action :set_own_project, only: %i[ new create edit update ]
  before_action :set_own_draft, only: %i[ edit update ]

  def show
    @project = Project.visible_to(Current.user).find(params[:project_id])
    @draft = @project.drafts.visible_to(Current.user).find_by!(number: params[:number])
    @chapters = @draft.chapters.visible_to(Current.user).without_text.includes(:posting)
    @whats_new = @draft.whats_new
    @earlier_draft = @draft.earlier_draft if @whats_new.any?
    @read_chapter_ids = Current.user.chapter_reads.where(chapter: @draft.chapters).pluck(:chapter_id)
    @readership = Current.user.invited_readerships.find_by(project: @project)
    @unread_comments = @draft.comments.unread.count if @project.writer == Current.user
  end

  # A box to paste a manuscript into, for one that isn't in a file.
  def new
    @draft = @project.drafts.new
  end

  def create
    @draft = @project.drafts.new(params.expect(draft: [ :manuscript, :form ]))

    if @draft.save
      redirect_to project_draft_path(@project, @draft.number), notice: @draft.saved_message
    else
      render :new, status: :unprocessable_content
    end
  end

  # The writer's notes on it, which can be changed even after readers can see the draft.
  def edit
  end

  def update
    @draft.update!(params.expect(draft: [ :notes ]))
    redirect_to project_draft_path(@project, @draft.number), notice: "Saved the notes."
  end

  private
    # Only the writer can add a draft, or change one.
    def set_own_project
      @project = Current.user.projects.find(params[:project_id])
    end

    def set_own_draft
      @draft = @project.drafts.find_by!(number: params[:number])
    end
end
