# Open Mic: chapters writers have shared with everyone on the app. Anyone signed in can list and read them. Only the
# chapter's writer puts it on Open Mic, changes its posting or takes it off.
class PostingsController < ApplicationController
  before_action :set_own_chapter, only: %i[ new create edit update destroy ]
  before_action :set_own_posting, only: %i[ edit update destroy ]

  def index
    @postings = Posting.visible_to(Current.user).includes(chapter: { draft: { project: :writer } }).order(created_at: :desc).page(params[:page])
  end

  def show
    @posting = Posting.visible_to(Current.user).find(params[:id])
    @chapter = @posting.chapter
    @project = @posting.project
    @for_writer = @project.writer == Current.user
    # Opening someone else's would give the demo a reader record on their project.
    return redirect_to postings_path, alert: "The demo can only open its own posting." if Current.user.demo? && !@for_writer
    # Opening it gives a reader a pseudonym, for the watermark and their comments.
    @readership = @posting.readership_for(Current.user)
    @comments = @chapter.comments.includes(readership: :user, votes: { readership: :user }).order(:created_at)
  end

  def new
    return redirect_to edit_project_draft_chapter_posting_path(@project, @draft.number, @chapter.position) if @chapter.posting

    @posting = Posting.new(chapter: @chapter)
  end

  def create
    @posting = Posting.new(posting_params.merge(chapter: @chapter))

    if @posting.save
      redirect_to project_draft_path(@project, @draft.number), notice: "#{@chapter.display_title} is on Open Mic."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @posting.update(posting_params)
      redirect_to project_draft_path(@project, @draft.number), notice: "Saved the Open Mic posting for #{@chapter.display_title}."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @posting.destroy
    redirect_to project_draft_path(@project, @draft.number), notice: "#{@chapter.display_title} is off Open Mic.", status: :see_other
  end

  private
    def set_own_chapter
      @project = Current.user.projects.find(params[:project_id])
      @draft = @project.drafts.find_by!(number: params[:draft_number])
      @chapter = @draft.chapters.without_text.find_by!(position: params[:chapter_position])
    end

    def set_own_posting
      @posting = @chapter.posting or raise ActiveRecord::RecordNotFound
    end

    def posting_params
      params.expect(posting: [ :title, :show_pen_name ])
    end
end
