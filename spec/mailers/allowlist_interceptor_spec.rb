require "rails_helper"

RSpec.describe AllowlistInterceptor do
  around do |example|
    ActionMailer::Base.register_interceptor(described_class)
    example.run
  ensure
    ActionMailer::Base.unregister_interceptor(described_class)
  end

  def allow_only(*addresses)
    allow(Rails.application.credentials).to receive(:mail_allowlist).and_return(addresses)
  end

  def deliver(**recipients)
    ActionMailer::Base.mail(from: "no-reply@example.com", subject: "Test", body: "Test", **recipients).deliver_now
  end

  it "lets mail through to an address on the list, whatever its case" do
    allow_only "Tester@example.com"
    expect { deliver(to: "tester@Example.com") }.to change(ActionMailer::Base.deliveries, :count).by(1)
  end

  it "drops mail to anyone else" do
    allow_only "tester@example.com"
    expect { deliver(to: "reader@example.com") }.not_to change(ActionMailer::Base.deliveries, :count)
  end

  it "logs that it dropped an email, without the address" do
    allow_only "tester@example.com"
    allow(Rails.logger).to receive(:info).and_call_original
    deliver(to: "reader@example.com")
    expect(Rails.logger).to have_received(:info).with("Email not sent: a recipient isn't on mail_allowlist (subject: Test)")
  end

  it "drops mail when any recipient isn't on the list, including cc and bcc" do
    allow_only "tester@example.com"
    expect { deliver(to: "tester@example.com", cc: "reader@example.com") }.not_to change(ActionMailer::Base.deliveries, :count)
    expect { deliver(to: "tester@example.com", bcc: "reader@example.com") }.not_to change(ActionMailer::Base.deliveries, :count)
  end

  it "drops everything when there's no list" do
    allow(Rails.application.credentials).to receive(:mail_allowlist).and_return(nil)
    expect { deliver(to: "tester@example.com") }.not_to change(ActionMailer::Base.deliveries, :count)
  end
end
