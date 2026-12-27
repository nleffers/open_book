# Moderators banning the commenter of a reported comment from the whole app.
class Moderation::AppBansController < Moderation::BaseController
  before_action :set_reported_comment

  def new
    @ban = Ban.new(user: @reported_comment.commenter, reported_comment: @reported_comment)
  end

  def create
    @ban = Ban.new(params.expect(ban: [ :reason ]).merge(user: @reported_comment.commenter, reported_comment: @reported_comment))

    if @ban.save
      redirect_to moderation_ban_path(@ban), notice: "Banned #{@ban.pseudonym} from Open Book."
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    # Not found if there's nobody left to ban, or it's a demo account. The page says how many projects banning them would hide.
    def set_reported_comment
      @reported_comment = ReportedComment.find(params[:reported_comment_id])
      raise ActiveRecord::RecordNotFound unless @reported_comment.commenter&.can_be_banned?

      @projects = @reported_comment.commenter.projects.count
    end
end
