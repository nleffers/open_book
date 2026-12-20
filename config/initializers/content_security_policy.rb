# Tells browsers to only run scripts and load files from this app. It's a second layer: if something
# harmful ever got past ManuscriptHtml, the browser would refuse to run it.
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.object_src      :none
    policy.base_uri        :self
    policy.form_action     :self
    policy.frame_ancestors :none
    policy.script_src      :self
    policy.style_src       :self
  end

  # Marks our own inline scripts (the import map) as allowed. Rails suggests using the session's ID, but
  # that's blank on someone's first visit, which would block all our JavaScript.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[ script-src style-src ]
end
