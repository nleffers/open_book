require "rails_helper"

RSpec.describe "Splits", type: :request do
  fixtures :users, :series, :projects, :drafts, :chapters, :readerships

  let(:novel) { projects(:novel) }
  let(:upload) { create_upload("Chapter 1\n\nThe lamp went out.\n\nChapter 2\n\nShe climbed.").tap(&:convert) }

  def save(**choices)
    post project_upload_split_path(novel, upload), params: { split: { way: "lines", kept: [ "", "0", "1" ], destination: "new" }.merge(choices) }
  end

  it "saves the chapters, hidden from readers, and deletes the upload" do
    sign_in_as users(:one)
    expect { save }.to change(novel.drafts, :count).by(1)
    draft = novel.drafts.last
    expect(response).to redirect_to(project_draft_path(novel, draft.number))
    expect(draft.chapters.map(&:title)).to eq([ "Chapter 1", "Chapter 2" ])
    expect(draft.chapters.map(&:viewable)).to eq([ false, false ])
    expect(Upload.where(id: upload.id)).to be_empty

    sign_in_as users(:two)
    get project_draft_path(novel, draft.number)
    expect(response).to have_http_status(:not_found)
  end

  it "shows the review again, as it was, when a choice is missing" do
    sign_in_as users(:one)
    expect { save(destination: nil, kept: [ "", "1" ]) }.not_to change(Chapter, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("The draft isn&#39;t chosen", "The text before the first chapter needs a decision")
    ticked = Nokogiri::HTML5(response.body).css("main li input[type=checkbox]").map { |box| box.key?("checked") }
    expect(ticked).to eq([ false, true ])
  end

  it "can't be saved twice" do
    sign_in_as users(:one)
    save
    expect { save }.not_to change(Chapter, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "isn't found by a reader or a stranger, or before it's converted" do
    [ users(:two), users(:four) ].each do |user|
      sign_in_as user
      expect { save }.not_to change(Chapter, :count)
      expect(response).to have_http_status(:not_found)
    end

    sign_in_as users(:one)
    post project_upload_split_path(novel, create_upload), params: { split: { destination: "new" } }
    expect(response).to have_http_status(:not_found)
  end
end
