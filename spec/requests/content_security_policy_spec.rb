require "rails_helper"

RSpec.describe "Content Security Policy", type: :request do
  def policy = response.headers["Content-Security-Policy"]
  def nonce = policy[/script-src 'self' 'nonce-([^']+)'/, 1]

  it "only allows this app's own scripts" do
    get new_session_path
    expect(policy).to include("default-src 'self'", "object-src 'none'", "frame-ancestors 'none'")
    expect(policy).not_to include("unsafe-inline")
  end

  it "allows the page's own inline scripts, even on someone's first visit" do
    get new_session_path
    inline_scripts = Nokogiri::HTML5(response.body).css("script:not([src])")
    expect(nonce).to be_present
    expect(inline_scripts).to be_present
    expect(inline_scripts.map { |script| script["nonce"] }).to all(eq(nonce))
  end

  it "uses a new code on every page" do
    get new_session_path
    first = nonce
    get new_session_path
    expect(nonce).not_to eq(first)
  end
end
