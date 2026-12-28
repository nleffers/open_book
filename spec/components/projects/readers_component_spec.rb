require "rails_helper"

RSpec.describe Projects::ReadersComponent, type: :component do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:reader) { readerships(:reader) }

  def readers(readerships: [], invitations: [], bans: [])
    render_inline(described_class.new(project: novel, readerships:, invitations:, bans:))
  end

  it "says nobody can see it, until someone can or is invited" do
    readers
    expect(page).to have_text("Nobody else can see this project yet.")
    expect(page).to have_field("Invite a reader by email address")
    expect(page).to have_no_css("h3")

    readers(readerships: [ reader ])
    expect(page).to have_no_text("Nobody else")
    expect(page.find("li span", match: :first).text).to eq("two@example.com, as Quiet Heron")
    expect(page.all("li button, li a").map { _1["aria-label"] }).to eq([ "Remove two@example.com", "Ban two@example.com" ])
  end

  it "says which invites have expired" do
    invitations = %w[ new@example.com old@example.com ].map { novel.invitations.create!(email_address: _1) }
    invitations.last.update_columns(updated_at: 1.year.ago)
    readers(invitations:)
    expect(page).to have_no_text("Nobody else")
    expect(page.all("li span").map(&:text)).to eq([ "new@example.com, sent less than a minute ago", "old@example.com, sent about 1 year ago (expired)" ])
  end

  it "links to the writer's own bans, but not to a moderator's" do
    comment = chapters(:opening).comments.create!(readership: reader, body: "Rubbish", start_offset: 4, end_offset: 8)
    own = reader.bans.create!(reason: "Rude", appeal: "Sorry", appealed_at: Time.current)
    moderators = reader.bans.create!(reason: "Rude", reported_comment: ReportedComment.for(comment))
    readers(bans: [ own, moderators ])
    expect(page.all("li").map { _1.text.squish }).to eq([ "Quiet Heron, appeal waiting", "Quiet Heron, by a moderator" ])
    expect(page.all("li a").map { _1["href"] }).to eq([ "/projects/#{novel.id}/bans/#{own.id}" ])
  end
end
