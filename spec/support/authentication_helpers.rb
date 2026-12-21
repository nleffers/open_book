# Signs in through the real sign-in form, the way a browser would.
module AuthenticationHelpers
  def sign_in_as(user, password: "plum-harbour-kettle-8317")
    post session_path, params: { email_address: user.email_address, password: password }
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
  config.include ActiveSupport::Testing::TimeHelpers
end
