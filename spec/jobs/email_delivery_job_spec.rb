require "rails_helper"

RSpec.describe EmailDeliveryJob, type: :job do
  include ActiveJob::TestHelper

  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:mail_server) { instance_double(Mail::TestMailer) }
  let(:sent) { [] }
  let(:tried_at) { [] }

  before { allow(Mail::TestMailer).to receive(:new).and_return(mail_server) }

  def refuse(error = Net::SMTPFatalError.new("550 Over the limit"))
    allow(mail_server).to receive(:deliver!) do |mail|
      sent << mail
      raise error
    end
  end

  def accept = allow(mail_server).to(receive(:deliver!) { |mail| sent << mail })

  # Goes to just after the waiting email is next due, since travel_to drops fractions of a second, and tries it.
  def try_again
    travel_to Time.iso8601(enqueued_jobs.sole["scheduled_at"]) + 1.second if enqueued_jobs.sole["scheduled_at"]
    tried_at << Time.current
    perform_enqueued_jobs(at: Time.current)
  end

  it "sends the app's emails" do
    expect(ApplicationMailer.subclasses.map(&:delivery_job)).to all(eq(described_class))
  end

  it "tries an email again until it's sent, with a new link each time" do
    PasswordsMailer.reset(users(:one)).deliver_later
    refuse
    3.times { try_again }
    accept
    try_again
    expect(enqueued_jobs).to be_empty
    links = sent.map { |mail| mail.text_part.decoded[%r{passwords/([^/\s]+)}, 1] }
    expect(links.uniq.size).to eq(4)
    expect(User.find_by_password_reset_token(links.last)).to eq(users(:one))
  end

  it "covers a day's limit being used up, and gives up after about 7 days" do
    PasswordsMailer.reset(users(:one)).deliver_later
    refuse
    19.times { try_again }
    expect { try_again }.to raise_error(Net::SMTPFatalError)
    expect(enqueued_jobs).to be_empty
    expect(tried_at.last - tried_at.first).to be_between(6.days, 8.days)
    # A short outage is over in minutes.
    expect(tried_at.fourth - tried_at.first).to be < 5.minutes
    # Within half a day of the limit starting again, whenever it was used up.
    expect(tried_at.select { _1 < tried_at.first + 36.hours }.each_cons(2).map { |before, after| after - before }).to all(be < 12.hours)
  end

  it "tries again whatever the reason it couldn't be sent, and reports it" do
    allow(Rails.error).to receive(:report)
    [ Net::SMTPServerBusy.new("450"), Net::SMTPUnknownError.new("999"), Net::OpenTimeout.new, Errno::ECONNREFUSED.new, EOFError.new ].each do |error|
      refuse error
      PasswordsMailer.reset(users(:one)).deliver_later
      try_again
      expect(Rails.error).to have_received(:report).with(error, any_args)
      expect(enqueued_jobs.size).to eq(1)
      clear_enqueued_jobs
    end
  end

  it "doesn't try again after a bug" do
    refuse NoMethodError.new("oops")
    PasswordsMailer.reset(users(:one)).deliver_later
    expect { try_again }.to raise_error(NoMethodError)
    expect(enqueued_jobs).to be_empty
  end

  it "drops a notification that isn't wanted any more by then" do
    NotificationsMailer.new_chapters(readerships(:reader), drafts(:first), new_draft: true).deliver_later
    refuse
    try_again
    readerships(:reader).update!(emails: false)
    accept
    expect { try_again }.not_to change(sent, :size)
    expect(enqueued_jobs).to be_empty
  end
end
