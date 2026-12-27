require "rails_helper"

RSpec.describe "Series", type: :request do
  fixtures :users, :series, :projects, :readerships

  let(:saga) { series(:saga) }

  # The books on the series page, in order.
  def books = Nokogiri::HTML5(response.body).css("main ol li span a").map(&:text)

  it "can be created and renamed by its writer" do
    sign_in_as users(:one)
    get new_series_path
    expect(response).to have_http_status(:ok)
    post series_index_path, params: { series: { title: "The Tide Tables" } }
    created = users(:one).series.find_by!(title: "The Tide Tables")
    expect(response).to redirect_to(series_path(created))

    get edit_series_path(created)
    expect(response.body).to include("The Tide Tables")
    patch series_path(created), params: { series: { title: "The Tides" } }
    expect(response).to redirect_to(series_path(created))
    expect(created.reload.title).to eq("The Tides")
  end

  it "needs a title" do
    sign_in_as users(:one)
    expect { post series_index_path, params: { series: { title: "" } } }.not_to change(Series, :count)
    expect(response).to have_http_status(:unprocessable_content)
    patch series_path(saga), params: { series: { title: "" } }
    expect(response).to have_http_status(:unprocessable_content)
    # The link back still has the title it has now.
    expect(Nokogiri::HTML5(response.body).at_css("main a[href='#{series_path(saga)}']").text).to eq("The Salt Road")
  end

  it "can be deleted by its writer, and its books stay" do
    sign_in_as users(:one)
    expect { delete series_path(saga) }.not_to change(Project, :count)
    expect(response).to redirect_to(root_path)
    expect(Series.exists?(saga.id)).to be(false)
    follow_redirect!
    expect(response.body).to include("Deleted The Salt Road.", "The Lighthouse", "The Harbour")
  end

  it "lists its books in order, and moves them" do
    sign_in_as users(:one)
    get series_path(saga)
    expect(books).to eq([ "The Lighthouse", "The Harbour" ])

    patch series_position_path(saga), params: { project_id: projects(:novel).id, direction: "down" }
    follow_redirect!
    expect(books).to eq([ "The Harbour", "The Lighthouse" ])

    patch series_position_path(saga), params: { project_id: projects(:novel).id, direction: "up" }
    follow_redirect!
    expect(books).to eq([ "The Lighthouse", "The Harbour" ])
  end

  it "only offers moves that are possible" do
    sign_in_as users(:one)
    get series_path(saga)
    expect(response.body).to include("Move down: The Lighthouse", "Move up: The Harbour")
    expect(response.body).not_to include("Move up: The Lighthouse")
    expect(response.body).not_to include("Move down: The Harbour")
  end

  it "isn't found by anyone but its writer, even a reader of its books" do
    sign_in_as users(:two)
    get series_path(saga)
    expect(response).to have_http_status(:not_found)
    patch series_path(saga), params: { series: { title: "Mine now" } }
    expect(response).to have_http_status(:not_found)
    patch series_position_path(saga), params: { project_id: projects(:novel).id, direction: "down" }
    expect(response).to have_http_status(:not_found)
    delete series_path(saga)
    expect(response).to have_http_status(:not_found)
    expect(saga.reload.title).to eq("The Salt Road")
  end

  it "can't move a book from outside the series" do
    outside = users(:one).projects.create!(title: "The Crossing")
    sign_in_as users(:one)
    patch series_position_path(saga), params: { project_id: outside.id, direction: "up" }
    expect(response).to have_http_status(:not_found)
  end

  it "needs sign-in" do
    get series_path(saga)
    expect(response).to redirect_to(new_session_path)
  end
end
