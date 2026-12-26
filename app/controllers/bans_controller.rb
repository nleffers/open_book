# The writer banning someone from their project, by pseudonym. What's shown here never says if the person has another one.
class BansController < ApplicationController
  before_action :set_project
  before_action :set_readership, only: %i[ new create ]
  before_action :set_ban, only: %i[ show destroy ]

  def new
    if ban = @readership.bans.current.by_writers.first
      redirect_to project_ban_path(@project, ban)
    else
      @ban = @readership.bans.new
    end
  end

  def create
    @ban = @readership.bans.new(params.expect(ban: [ :reason ]))

    if @ban.save
      redirect_to project_ban_path(@project, @ban), notice: "Banned #{@readership.pseudonym}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  # Lifts it. The record stays.
  def destroy
    @ban.lift!
    redirect_to project_ban_path(@project, @ban), notice: "Lifted the ban on #{@ban.readership.pseudonym}.", status: :see_other
  end

  private
    def set_project
      @project = Current.user.projects.find(params[:project_id])
    end

    def set_readership
      @readership = @project.readerships.find(params[:readership_id])
    end

    def set_ban
      @ban = @project.bans.by_writers.find(params[:id])
    end
end
