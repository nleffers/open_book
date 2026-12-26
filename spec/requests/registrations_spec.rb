require "rails_helper"

RSpec.describe "Sign-up", type: :request do
  let(:params) do
    { user: { name: "Ada Reader", pen_name: "A. Reader", email_address: "reader@example.com", password: "correct horse battery staple",
              password_confirmation: "correct horse battery staple", adult_confirmation: "1" } }
  end

  it "shows the sign-up form with the 18+ confirmation" do
    get new_registration_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("I&#39;m 18 or older")
  end

  it "creates the account, records the 18+ confirmation and emails a link, without signing anyone in" do
    expect { post registration_path, params: params }.to change(User, :count).by(1).and have_enqueued_mail(RegistrationsMailer, :confirm)

    user = User.find_by!(email_address: "reader@example.com")
    expect(user.adult_confirmed_at).to be_present
    expect([ user.name, user.pen_name ]).to eq([ "Ada Reader", "A. Reader" ])
    expect(user.email_address_confirmed_at).to be_nil
    expect(user.sessions).to be_empty
    expect(response).to redirect_to(new_session_path)
    follow_redirect!
    expect(response.body).to include("sent a link to reader@example.com")
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "refuses without a name" do
    params[:user][:name] = ""
    expect { post registration_path, params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "refuses without the 18+ confirmation" do
    params[:user][:adult_confirmation] = "0"
    expect { post registration_path, params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Open Book is only for people 18 or older")
  end

  it "refuses a password that's too short" do
    params[:user].merge!(password: "too short", password_confirmation: "too short")
    expect { post registration_path, params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "refuses a password that has appeared in a data breach" do
    stub_pwned_password("correct horse battery staple")
    expect { post registration_path, params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("known data breach")
  end

  it "refuses when the passwords don't match" do
    params[:user][:password_confirmation] = "something else entirely"
    expect { post registration_path, params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end
end
