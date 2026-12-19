require "rails_helper"

RSpec.describe Project, type: :model do
  fixtures :users, :series, :projects, :drafts, :chapters

  def build_project(**attributes)
    Project.new({ writer: users(:one), title: "The Crossing" }.merge(attributes))
  end

  it "needs a title and a writer, but not a description or a series" do
    expect(build_project).to be_valid
    expect(build_project(title: "")).not_to be_valid
    expect(build_project(writer: nil)).not_to be_valid
  end

  it "can be renamed" do
    projects(:novel).update!(title: "The Keeper")
    expect(projects(:novel).reload.title).to eq("The Keeper")
  end

  describe "in a series" do
    it "needs a place that isn't taken" do
      expect(build_project(series: series(:saga), series_position: 3)).to be_valid
      expect(build_project(series: series(:saga))).not_to be_valid
      expect(build_project(series: series(:saga), series_position: 1)).not_to be_valid
    end

    it "can't join another writer's series" do
      project = build_project(writer: users(:two), series: series(:saga), series_position: 3)
      expect(project).not_to be_valid
      expect(project.errors[:series]).to include("must belong to the same writer")
    end
  end

  it "deletes its drafts and their chapters, and leaves the rest of the series" do
    projects(:novel).destroy!
    expect([ Draft.count, Chapter.count ]).to eq([ 0, 0 ])
    expect(series(:saga).projects).to eq([ projects(:sequel) ])
  end
end
