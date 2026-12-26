require "rails_helper"

RSpec.describe ModerationMailer, type: :mailer do
  fixtures :users

  it "says how many comments were reported, and links to them" do
    { 1 => "1 comment has been reported", 3 => "3 comments have been reported" }.each do |count, words|
      mail = described_class.reported_comments(users(:moderator), count)
      expect(mail).to have_attributes(to: [ "moderator@example.com" ], subject: words)
      [ mail.html_part, mail.text_part ].each { expect(_1.body.to_s).to include(words, "http://example.com/moderation") }
    end
  end
end
