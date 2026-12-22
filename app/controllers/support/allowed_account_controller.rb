# Pages with what's in a user's account. Only while the user allows support to see it (AccessRequest). Nothing here
# changes anything.
class Support::AllowedAccountController < Support::BaseController
  before_action :set_allowed_user

  private
    def set_allowed_user
      @user = User.find(params[:user_id])
      raise ActiveRecord::RecordNotFound unless @user.support_can_see?
    end
end
