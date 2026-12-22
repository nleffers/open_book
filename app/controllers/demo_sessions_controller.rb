# "Try the demo": signs in as the demo writer from db/seeds.rb, without a password. It can't change anything (#31).
class DemoSessionsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, with: -> { redirect_to new_session_path, alert: "Try again later." }

  def create
    if writer = User.demo_writer
      start_new_session_for writer
      redirect_to root_path
    else
      redirect_to new_session_path, alert: "The demo isn't set up."
    end
  end
end
