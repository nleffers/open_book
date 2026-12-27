# Finding a user by email address, and what support can see about them: their profile always, and everything in their
# account while they allow it.
class Support::UsersController < Support::BaseController
  def index
    return if params[:email_address].blank?

    if user = User.find_by(email_address: params[:email_address].strip.downcase)
      redirect_to support_user_path(user)
    else
      flash.now[:alert] = "No account has that email address."
    end
  end

  def show
    @user = User.find(params[:id])
    @access_requests = @user.access_requests.includes(:support_user).reverse
    @active_request = @user.access_requests.active.last
    @pending_request = @user.access_requests.pending.last

    if @active_request
      @projects = @user.projects.order(:title)
      @series = @user.series.includes(:projects).order(:title)
    end
  end
end
