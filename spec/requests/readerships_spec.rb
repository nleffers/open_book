require "rails_helper"

RSpec.describe "Readers", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships
  let(:novel) { projects(:novel) }

  it "lets the writer remove a reader, who can't read it any more" do
    sign_in_as users(:one)
    expect { delete project_readership_path(novel, readerships(:reader)) }.not_to change(Readership, :count)

    sign_in_as users(:two)
    get project_path(novel)
    expect(response).to have_http_status(:not_found)
  end

  describe "taking a removed reader off the pages they have open" do
    def broadcasts_to(readership) = ActionCable.server.pubsub.broadcasts(Turbo::StreamsChannel.send(:stream_name_from, readership))
    # Whether the page that came back listens to this reader's own stream.
    def listens_to?(readership)
      Nokogiri::HTML5(response.body).at_css(%(main turbo-cable-stream-source[signed-stream-name="#{Turbo::StreamsChannel.signed_stream_name(readership)}"])).present?
    end

    before { ActionCable.server.pubsub.clear }

    it "tells that reader's pages, and nobody else's" do
      other = novel.readerships.create!(user: users(:four))
      sign_in_as users(:one)
      delete project_readership_path(novel, readerships(:reader))
      expect(broadcasts_to(readerships(:reader)).sole).to include('targets=\\"main\\"', "You no longer have access to", "The Lighthouse")
      expect(broadcasts_to(other)).to be_empty
    end

    it "says nothing when a reader leaves by themselves" do
      sign_in_as users(:two)
      delete project_readership_path(novel, readerships(:reader))
      expect(broadcasts_to(readerships(:reader))).to be_empty
    end

    it "has the project, draft and chapter pages listening, for a reader only, and not kept for the Back button" do
      paths = [ project_path(novel), project_draft_path(novel, 1), project_draft_chapter_path(novel, 1, 1) ]
      sign_in_as users(:two)
      paths.each do |path|
        get path
        expect(listens_to?(readerships(:reader))).to be(true)
        expect(response.body).to include('<meta name="turbo-cache-control" content="no-cache">')
      end

      sign_in_as users(:one)
      paths.each do |path|
        get path
        expect(listens_to?(readerships(:reader))).to be(false)
        expect(response.body).not_to include("turbo-cache-control")
      end
    end
  end

  it "lets a reader leave, and keeps their comments" do
    comment = chapters(:opening).comments.create!(readership: readerships(:reader), body: "Lovely.", start_offset: 0, end_offset: 3)
    readerships(:reader).notifications.create!(draft: drafts(:first), new_draft: true)
    sign_in_as users(:two)
    get project_path(novel)
    expect(response.body).to include("Leave project")

    delete project_readership_path(novel, readerships(:reader))
    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("You've left The Lighthouse.")
    expect(comment.reload.readership.pseudonym).to eq("Quiet Heron")
    expect(users(:two).notifications).to be_empty
    get project_path(novel)
    expect(response).to have_http_status(:not_found)
  end

  it "gives a reader who left a new pseudonym if they're invited back" do
    sign_in_as users(:two)
    delete project_readership_path(novel, readerships(:reader))
    readership = novel.invitations.create!(email_address: "two@example.com").accept(users(:two))
    expect(readership.pseudonym).not_to eq("Quiet Heron")
  end

  it "doesn't let anyone else remove a reader, or the demo leave" do
    other = novel.readerships.create!(user: users(:four))
    [ users(:two), users(:three) ].each do |user|
      sign_in_as user
      delete project_readership_path(novel, other)
      expect(response).to have_http_status(:not_found)
    end

    users(:four).update!(demo: true)
    sign_in_as users(:four)
    delete project_readership_path(novel, other)
    expect(other.reload.removed_at).to be_nil
  end

  it "doesn't offer the writer to leave" do
    sign_in_as users(:one)
    get project_path(novel)
    expect(response.body).not_to include("Leave project")
  end
end
