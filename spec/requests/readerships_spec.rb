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

  it "is only for the writer" do
    sign_in_as users(:two)
    delete project_readership_path(novel, readerships(:reader))
    expect(response).to have_http_status(:not_found)
    expect(readerships(:reader).reload.removed_at).to be_nil
  end
end
