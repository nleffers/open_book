# A user allowing support's request to see their account, from the banner at the top of each page.
class ApprovalsController < ApplicationController
  def create
    Current.user.access_requests.pending.find(params[:access_request_id]).allow!
    redirect_back_or_to root_path, notice: "Support can see your account for the next #{AccessRequest::DURATION.inspect}."
  end
end
