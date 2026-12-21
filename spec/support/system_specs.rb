# Specs that need JavaScript run in headless Chrome. Capybara and Selenium talk to the test server and to Chrome
# over localhost, so WebMock lets localhost through for these specs only. Everything else is still blocked.
RSpec.configure do |config|
  config.before(:each, type: :system) do
    WebMock.disable_net_connect!(allow_localhost: true)
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]
  end

  # After Capybara has closed the page, which also talks to Chrome.
  config.append_after(:each, type: :system) do
    WebMock.disable_net_connect!
  end
end
