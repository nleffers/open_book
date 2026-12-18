require "webmock/rspec"

# Specs never call the real Pwned Passwords API. By default it reports every password as unseen;
# stub_pwned_password makes it report one password as found in breaches.
module PwnedPasswordsHelpers
  RANGE_URL = %r{\Ahttps://api\.pwnedpasswords\.com/range/[0-9A-F]{5}\z}

  def stub_pwned_password(password, count: 1)
    sha1 = Digest::SHA1.hexdigest(password).upcase
    stub_request(:get, "https://api.pwnedpasswords.com/range/#{sha1[0, 5]}")
      .to_return(body: "#{sha1[5..]}:#{count}\r\n")
  end
end

RSpec.configure do |config|
  config.include PwnedPasswordsHelpers

  config.before do
    stub_request(:get, PwnedPasswordsHelpers::RANGE_URL).to_return(body: "")
  end
end
