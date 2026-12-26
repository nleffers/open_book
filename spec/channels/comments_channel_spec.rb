require "rails_helper"

RSpec.describe CommentsChannel, type: :channel do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  def subscribe_to(chapter, audience, as:)
    stub_connection current_user: users(as)
    subscribe signed_stream_name: Turbo::StreamsChannel.signed_stream_name([ chapter, audience ])
  end

  it "lets a reader follow the readers' stream of a chapter they can see" do
    subscribe_to chapters(:opening), :readers, as: :two
    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(Turbo::StreamsChannel.send(:stream_name_from, [ chapters(:opening), :readers ]))
  end

  it "lets the writer follow the writer's stream, of any chapter" do
    subscribe_to chapters(:storm), :writer, as: :one
    expect(subscription).to be_confirmed
  end

  it "keeps a reader off the writer's stream" do
    subscribe_to chapters(:opening), :writer, as: :two
    expect(subscription).to be_rejected
  end

  it "keeps a reader off a chapter they can't see" do
    subscribe_to chapters(:storm), :readers, as: :two
    expect(subscription).to be_rejected
  end

  it "keeps out a removed reader and a stranger, even with a stream name they were given before" do
    %i[ three four ].each do |user|
      subscribe_to chapters(:opening), :readers, as: user
      expect(subscription).to be_rejected
    end
  end

  it "lets anyone follow the Open Mic stream of a chapter while it's on Open Mic, and only then" do
    subscribe_to chapters(:storm), :open_mic, as: :four
    expect(subscription).to be_rejected

    Posting.create!(chapter: chapters(:storm))
    subscribe_to chapters(:storm), :open_mic, as: :four
    expect(subscription).to be_confirmed
  end

  it "keeps someone who's banned from the project off its Open Mic streams" do
    Posting.create!(chapter: chapters(:opening)).readership_for(users(:four)).bans.create!(reason: "Rude")
    subscribe_to chapters(:opening), :open_mic, as: :four
    expect(subscription).to be_rejected
  end

  it "keeps an Open Mic reader off the readers' stream" do
    Posting.create!(chapter: chapters(:opening)).readership_for(users(:four))
    subscribe_to chapters(:opening), :readers, as: :four
    expect(subscription).to be_rejected
  end

  it "turns away a stream name that wasn't signed by the app, or isn't a chapter's" do
    stub_connection current_user: users(:two)
    subscribe signed_stream_name: "made-up"
    expect(subscription).to be_rejected

    subscribe signed_stream_name: Turbo::StreamsChannel.signed_stream_name([ projects(:novel), :readers ])
    expect(subscription).to be_rejected
  end
end
