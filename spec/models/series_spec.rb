require "rails_helper"

RSpec.describe Series, type: :model do
  fixtures :users, :series, :projects

  it "needs a title and a writer" do
    expect(Series.new(writer: users(:one), title: "The Salt Road")).to be_valid
    expect(Series.new(writer: users(:one))).not_to be_valid
    expect(Series.new(title: "The Salt Road")).not_to be_valid
  end

  it "lists its projects in order" do
    prequel = Project.create!(writer: users(:one), title: "The Crossing", series: series(:saga), series_position: 3)
    projects(:novel).update!(series_position: 4)
    expect(series(:saga).projects).to eq([ projects(:sequel), prequel, projects(:novel) ])
  end

  it "keeps its projects when it's deleted" do
    expect { series(:saga).destroy! }.not_to change(Project, :count)
    expect(projects(:novel).reload.series).to be_nil
  end
end
