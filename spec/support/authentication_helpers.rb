# Signs in through the real sign-in form, the way a browser would. Staff accounts skip the second step, which has its own specs.
module AuthenticationHelpers
  def sign_in_as(user, password: "plum-harbour-kettle-8317")
    post session_path, params: { email_address: user.email_address, password: password }
    user.sessions.last&.touch(:second_step_at) if user.staff?
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
  config.include ActiveSupport::Testing::TimeHelpers
end
