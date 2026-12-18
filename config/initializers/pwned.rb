# Settings for the pwned gem, which checks new passwords against Pwned Passwords (#11).
# - Short timeouts: the gem sets none, so Ruby's 60-second defaults would apply, and a slow API
#   could hold up sign-up for minutes. When the API can't be reached, the password is accepted
#   (see User).
# - Add-Padding: every response is padded to 800-1,000 entries, so its size doesn't hint at the
#   hash prefix that was asked for.
Pwned.default_request_options = {
  open_timeout: 2,
  read_timeout: 3,
  headers: { "Add-Padding" => "true" }
}
