# Support asking a user to let it see their account. The user answers from a banner on every page.
class Support::AccessRequestsController < Support::BaseController
  def create
    user = User.find(params[:user_id])
    user.access_requests.create!(support_user: Current.user) unless user.support_can_see? || user.access_requests.pending.exists?
    redirect_to support_user_path(user), notice: "Asked #{user.email_address} to let support see their account."
  end
end
