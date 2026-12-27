require "useragent"

module SessionsHelper
  DEVICES = { "Macintosh" => "Mac", "X11" => "Linux" }

  # Such as "Safari on iPhone". Rails uses the same gem for allow_browser. Browsers can say they're something else: Edge comes out as
  # Chrome.
  def device_name(session)
    browser = UserAgent.parse(session.user_agent)
    return "Unknown device" unless browser.platform

    # Firefox gives Android's version too.
    platform = browser.platform.sub(/ [\d.]+\z/, "")
    "#{browser.browser} on #{DEVICES.fetch(platform, platform)}"
  end
end
