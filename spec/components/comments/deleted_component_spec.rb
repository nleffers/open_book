require "rails_helper"

RSpec.describe Comments::DeletedComponent, type: :component do
  it "says who deleted it" do
    render_inline(described_class.new(comment: Comment.new))
    expect(page).to have_text("This comment was deleted by the commenter.")

    render_inline(described_class.new(comment: Comment.new(deleted_by_moderator: true)))
    expect(page).to have_text("This comment was deleted by a moderator.")
  end
end
