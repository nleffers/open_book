require "rails_helper"

RSpec.describe ModerationMailer, type: :mailer do
  fixtures :users

  let(:reports) { "http://example.com/moderation" }
  let(:appeals) { "http://example.com/moderation/bans" }

  it "says what's new, and links to it" do
    {
      [ 1, 0 ] => [ "1 comment has been reported", [ reports ] ],
      [ 3, 0 ] => [ "3 comments have been reported", [ reports ] ],
      [ 0, 1 ] => [ "There is 1 new appeal", [ appeals ] ],
      [ 3, 2 ] => [ "3 comments have been reported, and there are 2 new appeals", [ reports, appeals ] ]
    }.each do |counts, (words, links)|
      mail = described_class.news(users(:moderator), *counts)
      expect(mail).to have_attributes(to: [ "moderator@example.com" ], subject: words)
      expect(mail.html_part.body.to_s).to include(words)
      expect(Nokogiri::HTML5(mail.html_part.body.to_s).css("a").pluck("href")).to eq(links)
      expect(mail.text_part.body.to_s).to include(words)
      expect(mail.text_part.body.to_s.scan(%r{http://\S+})).to eq(links)
    end
  end
end
