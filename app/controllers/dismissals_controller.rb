# A user dismissing support's request to see their account, from the banner at the top of each page.
class DismissalsController < ApplicationController
  def create
    Current.user.access_requests.pending.find(params[:access_request_id]).dismiss!
    redirect_back_or_to root_path, notice: "Dismissed support's request."
  end
end
