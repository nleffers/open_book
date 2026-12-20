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

  describe "moving a book" do
    let(:saga) { series(:saga) }
    let(:titles) { saga.projects.reload.map(&:title) }

    # Places 3 and 4 are empty, as if books had left the series.
    before { Project.create!(writer: users(:one), title: "The Crossing", series: saga, series_position: 5) }

    it "swaps it with the one above or below, even across a gap" do
      saga.move_up(saga.projects.last)
      expect(titles).to eq([ "The Lighthouse", "The Crossing", "The Harbour" ])
    end

    it "can move one down" do
      saga.move_down(projects(:novel))
      expect(titles).to eq([ "The Harbour", "The Lighthouse", "The Crossing" ])
    end

    it "does nothing at either end" do
      saga.move_up(projects(:novel))
      saga.move_down(saga.projects.last)
      expect(titles).to eq([ "The Lighthouse", "The Harbour", "The Crossing" ])
    end
  end

  it "keeps its projects when it's deleted" do
    expect { series(:saga).destroy! }.not_to change(Project, :count)
    expect(projects(:novel).reload.series).to be_nil
  end
end
