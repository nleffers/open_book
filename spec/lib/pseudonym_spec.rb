require "rails_helper"

RSpec.describe Pseudonym do
  it "has thousands of different names" do
    expect(Pseudonym::ALL.uniq.size).to eq(Pseudonym::ALL.size)
    expect(Pseudonym::ALL.size).to be > 5_000
  end

  it "never picks one that's taken" do
    expect(Pseudonym.pick(except: Pseudonym::ALL - [ "Quiet Heron" ])).to eq("Quiet Heron")
  end
end
