# A user allowing or dismissing support's request to see their account, from the banner at the top of each page.
class AccessRequestsController < ApplicationController
  before_action :set_pending_request

  def allow
    @access_request.allow!
    redirect_back_or_to root_path, notice: "Support can see your account for the next #{AccessRequest::DURATION.inspect}."
  end

  def dismiss
    @access_request.dismiss!
    redirect_back_or_to root_path, notice: "Dismissed support's request."
  end

  private
    def set_pending_request
      @access_request = Current.user.access_requests.pending.find(params[:id])
    end
end
