require "rails_helper"

RSpec.describe "Readers", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships
  let(:novel) { projects(:novel) }

  def add(email_address)
    post project_readerships_path(novel), params: { readership: { email_address: email_address } }
  end

  it "lets the writer add a reader, who can then read the project" do
    sign_in_as users(:one)
    expect { add " Four@example.com " }.to change(novel.readerships.current, :count).by(1)
    expect(response).to redirect_to(project_path(novel))

    sign_in_as users(:four)
    get project_path(novel)
    expect(response).to have_http_status(:ok)
  end

  it "says why someone can't be added" do
    sign_in_as users(:one)
    { "nobody@example.com" => "No account has that email address.",
      "two@example.com" => "They're already a reader of this project.",
      "one@example.com" => "You're the writer of this project." }.each do |email_address, reason|
      expect { add email_address }.not_to change(Readership, :count)
      expect(flash[:alert]).to eq(reason)
    end
  end

  it "lets the writer remove a reader, who can't read it any more" do
    sign_in_as users(:one)
    expect { delete project_readership_path(novel, readerships(:reader)) }.not_to change(Readership, :count)

    sign_in_as users(:two)
    get project_path(novel)
    expect(response).to have_http_status(:not_found)
  end

  it "is only for the writer" do
    sign_in_as users(:two)
    expect { add "four@example.com" }.not_to change(Readership, :count)
    expect(response).to have_http_status(:not_found)

    delete project_readership_path(novel, readerships(:reader))
    expect(response).to have_http_status(:not_found)
    expect(readerships(:reader).reload.removed_at).to be_nil
  end
end
