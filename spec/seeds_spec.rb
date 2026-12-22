require "rails_helper"

RSpec.describe "db/seeds.rb" do
  def seed = load Rails.root.join("db/seeds.rb")

  let(:project) { User.demo_writer.projects.sole }

  it "makes the demo writer's project, with two drafts, readers, comments, votes and an Open Mic posting" do
    seed
    expect(User.demo_writer).to have_attributes(name: "Demo Writer", pen_name: "Jane Austen", demo: true)
    expect(User.where(demo: true).count).to eq(4)
    expect(project.drafts.map { [ _1.number, _1.chapters.count, _1.chapters.viewable.count ] }).to eq([ [ 1, 3, 3 ], [ 2, 5, 4 ] ])
    expect(project.drafts.last.notes).to start_with("Added chapters 4 and 5.")
    expect(project.readerships.count).to eq(3)
    expect(Comment.count).to eq(6)
    expect(Vote.count).to eq(5)
    expect(Posting.sole).to have_attributes(title: "The famous first chapter", show_pen_name: true)
  end

  it "puts each comment on its passage, and italics in em" do
    seed
    opening = project.drafts.last.chapters.find_by!(position: 1)
    text = Nokogiri::HTML5.fragment(opening.body_html).text
    expect(opening.comments.order(:id).map { text[_1.start_offset..._1.end_offset] }.uniq).to eq([ "It is a truth universally acknowledged", "Mr. Bennet made no answer." ])
    expect(opening.body_html).to include("“<em>You</em> want to tell me")
  end

  it "changes nothing when it runs again" do
    seed
    expect { seed }.not_to change { [ User.count, Project.count, Chapter.count, Comment.count, Vote.count, Posting.count ] }
  end
end
