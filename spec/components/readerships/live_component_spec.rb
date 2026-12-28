require "rails_helper"

RSpec.describe Readerships::LiveComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  it "listens for this reader being removed" do
    render_inline(described_class.new(readership: readerships(:reader)))
    name = page.find("turbo-cable-stream-source", visible: :all)["signed-stream-name"]
    expect(Turbo::StreamsChannel.verified_stream_name(name)).to eq(readerships(:reader).to_gid_param)
  end
end
