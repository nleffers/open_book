require "rails_helper"

RSpec.describe BansHelper, type: :helper do
  it "says what's happened to a ban since" do
    ban = Ban.new
    expect(helper.ban_status(ban)).to be_nil
    ban.appealed_at = Time.current
    expect(helper.ban_status(ban)).to eq("appeal waiting")
    ban.turned_down_at = Time.current
    expect(helper.ban_status(ban)).to eq("appeal turned down")
    ban.lifted_at = Time.current
    expect(helper.ban_status(ban)).to eq("lifted")
  end
end
