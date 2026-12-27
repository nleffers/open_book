require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  fixtures :users

  it "is only for someone whose sign-in hasn't ended" do
    session = users(:one).sessions.create!
    cookies.signed[:session_id] = session.id
    connect "/cable"
    expect(connection.current_user).to eq(users(:one))

    session.update!(created_at: 31.days.ago)
    expect { connect "/cable" }.to have_rejected_connection
    session.destroy!
    expect { connect "/cable" }.to have_rejected_connection
  end
end
