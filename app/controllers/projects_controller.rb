class ProjectsController < ApplicationController
  before_action :set_own_project, only: %i[ edit update destroy ]
  before_action :set_series, only: %i[ new create edit update ]

  def show
    @project = Project.visible_to(Current.user).find(params[:id])
    @drafts = @project.drafts.visible_to(Current.user)

    if @project.writer == Current.user
      @uploads = @project.uploads.unfinished.order(:created_at)
      @readerships = @project.readerships.invited.includes(:user).order(:created_at)
      @invitations = @project.invitations.order(:created_at)
      @bans = @project.bans.current.includes(:readership).order(:created_at)
    else
      @readership = Current.user.invited_readerships.find_by!(project: @project)
      # Only the books this reader can open, so the list never hints that there are others.
      @series_books = Project.visible_to(Current.user).where(series: @project.series).order(:series_position) if @project.series
    end
  end

  def new
    @project = Current.user.projects.new
  end

  def create
    @project = Current.user.projects.new(project_params)

    if @project.save
      redirect_to @project, notice: "Project created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @project.update(project_params)
      redirect_to @project, notice: "Project saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    DeleteProjectJob.perform_later(@project)
    redirect_to root_path, notice: "#{@project.title} is being deleted.", status: :see_other
  end

  private
    # Only the writer can change a project.
    def set_own_project
      @project = Current.user.projects.find(params[:id])
    end

    # The ones a project can go in.
    def set_series
      @series = Current.user.series.order(:title)
    end

    def project_params
      params.expect(project: [ :title, :description, :series_id ])
    end
end
