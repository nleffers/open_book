require "rails_helper"

# The test environment has no cache, so this gives the limits one. They're the only thing that uses it here.
RSpec.describe "The daily limit on emails", type: :request do
  fixtures :users, :series, :projects

  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:user) { users(:one) }
  let(:password) { "plum-harbour-kettle-8317" }

  before { allow(ApplicationController.cache_store).to receive(:increment) { |*args, **options| cache.increment(*args, **options) } }

  # Minutes apart, so only the daily limit can stop them.
  def several(times)
    times.times do |i|
      travel 4.minutes
      yield i
    end
  end

  def sign_up(number, from: "192.0.2.1")
    post registration_path, env: { "REMOTE_ADDR" => from }, params: { user: { name: "Ada", email_address: "ada#{number}@example.com", password:,
      password_confirmation: password, adult_confirmation: "1" } }
  end

  def ask_for_reset(from: "192.0.2.1")
    post passwords_path, env: { "REMOTE_ADDR" => from }, params: { email_address: user.email_address }
  end

  def invite(number)
    post project_invitations_path(projects(:novel)), params: { invitation: { email_address: "reader#{number}@example.com" } }
  end

  def change_address(number)
    patch profile_path, params: { user: { unconfirmed_email_address: "new#{number}@example.com", password_challenge: password } }
  end

  it "stops sign-ups and password resets after 20 between them, for a day" do
    expect { several(20) { |i| i.even? ? sign_up(i) : ask_for_reset } }.to have_enqueued_mail.exactly(20).times

    expect { sign_up(21) }.not_to change(User, :count)
    expect(response).to redirect_to(new_registration_path)
    expect(flash[:alert]).to eq("Try again tomorrow.")
    expect { ask_for_reset }.not_to have_enqueued_mail
    expect(response).to redirect_to(new_password_path)
    expect(flash[:alert]).to eq("Try again tomorrow.")

    expect { ask_for_reset(from: "192.0.2.2") }.to have_enqueued_mail(PasswordsMailer, :reset)
    travel 1.day
    expect { ask_for_reset }.to have_enqueued_mail(PasswordsMailer, :reset)
  end

  it "stops new links for an address that isn't confirmed, but not signing in" do
    unconfirmed = users(:two).tap { |user| user.update!(email_address_confirmed_at: nil) }
    sign_in = ->(user) { post session_path, params: { email_address: user.email_address, password: password } }
    expect { several(21) { sign_in.(unconfirmed) } }.to have_enqueued_mail.exactly(20).times
    expect(response).to redirect_to(new_session_path)
    expect(flash[:alert]).to eq("Try again tomorrow.")

    sign_in.(user)
    expect(response).to redirect_to(root_path)
  end

  it "stops a writer's invites and changes of address after 20 between them, but nothing else on their profile" do
    sign_in_as user
    expect { several(20) { |i| i.even? ? invite(i) : change_address(i) } }.to have_enqueued_mail.exactly(20).times

    expect { invite(21) }.not_to change(Invitation, :count)
    expect(response).to redirect_to(project_path(projects(:novel)))
    expect(flash[:alert]).to eq("Try again tomorrow.")
    expect { change_address(21) }.not_to change { user.reload.unconfirmed_email_address }
    expect(response).to redirect_to(profile_path)
    expect(flash[:alert]).to eq("Try again tomorrow.")

    patch profile_path, params: { user: { name: "Someone Else" } }
    expect(user.reload.name).to eq("Someone Else")
  end

  it "counts each account by itself, even on the same connection" do
    sign_in_as user
    several(20) { |i| invite(i) }
    sign_in_as users(:two)
    expect { patch profile_path, params: { user: { unconfirmed_email_address: "new@example.com", password_challenge: password } } }
      .to have_enqueued_mail(EmailAddressesMailer, :confirm)
  end
end
