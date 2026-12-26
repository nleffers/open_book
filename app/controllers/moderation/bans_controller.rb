# Moderators banning the commenter of a reported comment from the project it's on, and every ban they've made, from the app too
# (Moderation::AppBansController).
class Moderation::BansController < Moderation::BaseController
  before_action :set_reported_comment, only: %i[ new create ]
  before_action :set_ban, only: %i[ show destroy ]

  # Appeals to answer first.
  def index
    @bans = Ban.by_moderators.appeals_first.includes(:readership, :reported_comment).page(params[:page])
  end

  def new
    if ban = @readership.bans.current.by_moderators.first
      redirect_to moderation_ban_path(ban)
    else
      @ban = @readership.bans.new
    end
  end

  def create
    @ban = @readership.bans.new(params.expect(ban: [ :reason ]).merge(reported_comment: @reported_comment))

    if @ban.save
      redirect_to moderation_ban_path(@ban), notice: "Banned #{@readership.pseudonym}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  # Lifts it. The record stays.
  def destroy
    @ban.lift!
    redirect_to moderation_ban_path(@ban), notice: "Lifted the ban on #{@ban.pseudonym}.", status: :see_other
  end

  private
    # The project's writer can't be banned from it, and once the project is deleted there's nothing to be banned from.
    def set_reported_comment
      @reported_comment = ReportedComment.find(params[:reported_comment_id])
      @readership = @reported_comment.readership or raise ActiveRecord::RecordNotFound
    end

    def set_ban
      @ban = Ban.by_moderators.find(params[:id])
    end
end
