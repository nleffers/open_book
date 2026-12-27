require "rails_helper"

RSpec.describe SessionsHelper, type: :helper do
  it "names the browser and device" do
    {
      "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1" => "Safari on iPhone",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36" => "Chrome on Mac",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:145.0) Gecko/20100101 Firefox/145.0" => "Firefox on Windows",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36" => "Chrome on Linux",
      "Mozilla/5.0 (Android 15; Mobile; rv:145.0) Gecko/145.0 Firefox/145.0" => "Firefox on Android",
      "curl/8.7.1" => "Unknown device",
      nil => "Unknown device"
    }.each { |user_agent, name| expect(helper.device_name(Session.new(user_agent:))).to eq(name) }
  end
end
