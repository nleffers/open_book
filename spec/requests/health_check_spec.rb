require "rails_helper"

RSpec.describe "Health check", type: :request do
  it "answers 200 at /up when the app boots" do
    get "/up"

    expect(response).to have_http_status(:ok)
  end

  it "answers 200 at /up/database, to anyone, only if the database does" do
    get "/up/database"
    expect(response).to have_http_status(:ok)

    allow(ActiveRecord::Base).to receive(:with_connection).and_raise(ActiveRecord::ConnectionNotEstablished)
    expect { get "/up/database" }.to raise_error(ActiveRecord::ConnectionNotEstablished)
  end

  it "has no page of errors without a password for it" do
    get "/solid_errors"

    expect(response).to have_http_status(:not_found)
  end
end
