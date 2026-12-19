require "rails_helper"

RSpec.describe Readership, type: :model do
  fixtures :users, :series, :projects, :readerships
  let(:novel) { projects(:novel) }

  it "gets a pseudonym that nobody in the project has had" do
    taken = [ "Quiet Heron", "Amber Finch" ]
    stub_const("Pseudonym::ALL", taken + [ "Bold Wren" ])
    expect(novel.readerships.create!(user: users(:four)).pseudonym).to eq("Bold Wren")
  end

  it "needs a user" do
    expect(novel.readerships.build).not_to be_valid
  end

  it "keeps its pseudonym" do
    expect { readerships(:reader).update(pseudonym: "Bold Wren") }.to raise_error(ActiveRecord::ReadonlyAttributeError)
  end

  it "keeps the old record and pseudonym when a removed reader is added back" do
    added_back = novel.readerships.create!(user: users(:three))
    expect(added_back.pseudonym).not_to eq("Amber Finch")
    expect(readerships(:removed).reload).to have_attributes(pseudonym: "Amber Finch", removed_at: be_present)
  end

  it "refuses someone who's already a reader, or the writer" do
    expect(novel.readerships.build(user: users(:two))).not_to be_valid
    expect(novel.readerships.build(user: users(:one))).not_to be_valid
    expect(projects(:sequel).readerships.build(user: users(:two))).to be_valid
  end

  it "is deleted with its project" do
    expect { novel.destroy! }.to change(Readership, :count).by(-2)
  end
end
