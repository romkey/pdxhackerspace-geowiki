# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Authentication" do
  describe "GET /" do
    it "renders the home page when logged out" do
      get root_path, headers: browser_headers

      expect(response).to have_http_status(:ok)
    end

    # Regression: json 3.x broke ActiveSupport's session cookie decoding, so any
    # request carrying a session cookie raised ArgumentError and returned 500.
    it "renders the home page after logging in with a database user" do
      user = create(:user)

      log_in_as(user)
      expect(response).to redirect_to(root_path)
      expect(cookies[Rails.application.config.session_options[:key]]).to be_present

      get root_path, headers: browser_headers
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /login" do
    it "rejects an invalid password" do
      user = create(:user)

      log_in_as(user, password: "wrong")

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "stores a bcrypt digest for local admin credentials" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("LOCAL_ADMIN_EMAIL", nil).and_return("admin@example.com")
      allow(ENV).to receive(:fetch).with("LOCAL_ADMIN_PASSWORD", nil).and_return("local-admin-secret")
      allow(ENV).to receive(:fetch).with("LOCAL_ADMIN_NAME", "Local Admin").and_return("Local Admin")

      post login_path,
           params: { email: "admin@example.com", password: "local-admin-secret" },
           headers: browser_headers

      expect(response).to redirect_to(root_path)
      user = User.find_by!(email: "admin@example.com")
      expect(user).to be_admin
      expect(user.password_digest).not_to eq("local-admin-secret")
      expect(user.authenticate("local-admin-secret")).to eq(user)
    end

    it "logs in a local non-admin from the environment" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("LOCAL_USER_EMAIL", nil).and_return("member@example.com")
      allow(ENV).to receive(:fetch).with("LOCAL_USER_PASSWORD", nil).and_return("local-user-secret")
      allow(ENV).to receive(:fetch).with("LOCAL_USER_NAME", "Local User").and_return("Local User")

      post login_path,
           params: { email: "member@example.com", password: "local-user-secret" },
           headers: browser_headers

      expect(response).to redirect_to(root_path)
      user = User.find_by!(email: "member@example.com")
      expect(user).not_to be_admin
      expect(user.authenticate("local-user-secret")).to eq(user)
    end
  end

  describe "authenticated-only pages" do
    it "redirects to the login page when logged out" do
      get new_map_path, headers: browser_headers

      expect(response).to redirect_to(login_path)
    end

    it "is accessible when logged in" do
      log_in_as(create(:user))

      get new_map_path, headers: browser_headers

      expect(response).to have_http_status(:ok)
    end
  end

  describe "admin-only pages" do
    it "redirects logged-out users to the login page" do
      get journal_path, headers: browser_headers

      expect(response).to redirect_to(login_path)
    end

    it "redirects non-admin users to the home page" do
      log_in_as(create(:user))

      get journal_path, headers: browser_headers

      expect(response).to redirect_to(root_path)
    end

    it "is accessible to admins" do
      log_in_as(create(:user, :admin))

      get journal_path, headers: browser_headers

      expect(response).to have_http_status(:ok)
    end
  end
end
