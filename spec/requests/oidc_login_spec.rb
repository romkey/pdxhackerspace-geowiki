# frozen_string_literal: true

require "rails_helper"
require "nokogiri"

RSpec.describe "OIDC login" do
  def login_page
    # HTML, not a registered MIME parser. response.parsed_body does not build a document.
    Nokogiri::HTML.parse(response.body) # rubocop:disable Rails/ResponseParsedBody
  end

  describe "GET /login" do
    it "renders a POST form named from the environment" do
      create(:user)
      with_env(EnvHelpers::OIDC_ENV) { get login_path, headers: browser_headers }

      form = login_page.at_css("form[action='/auth/authentik']")
      expect(response).to have_http_status(:ok)
      expect(form["method"]).to eq("post")
      expect(form["data-turbo"]).to eq("false")
      expect(form.at_css("[type='submit']")["value"]).to eq("Login via Hackerspace")
      expect(login_page.at_css("details form[action='/auth/authentik']")).to be_nil
    end

    it "hides the local form in a details element" do
      create(:user)
      with_env(EnvHelpers::OIDC_ENV) { get login_path, headers: browser_headers }

      details = login_page.at_css("details")
      expect(details.at_css("summary").text.strip).to eq("Or local login")
      expect(details.at_css("form[action='#{login_path}']")).to be_present
    end

    it "shows the local form when only a local user account is configured" do
      with_env(EnvHelpers::OIDC_ENV.merge("LOCAL_USER_EMAIL" => "member@example.com")) do
        get login_path, headers: browser_headers
      end

      expect(login_page.at_css("details form[action='#{login_path}']")).to be_present
    end

    it "omits local login when no local account exists" do
      with_env(EnvHelpers::OIDC_ENV) { get login_path, headers: browser_headers }

      expect(login_page.at_css("form[action='/auth/authentik']")).to be_present
      expect(login_page.at_css("details")).to be_nil
      expect(response.body).not_to include("Or local login")
    end

    it "shows the local form directly when OIDC is not configured" do
      with_env(EnvHelpers::OIDC_ENV.merge(
                 "AUTHENTIK_CLIENT_ID" => nil,
                 "AUTHENTIK_CLIENT_SECRET" => nil,
                 "LOCAL_ADMIN_EMAIL" => "admin@example.com"
               )) do
        get login_path, headers: browser_headers
      end

      expect(login_page.at_css("form[action='/auth/authentik']")).to be_nil
      expect(login_page.at_css("details")).to be_nil
      expect(login_page.at_css("form[action='#{login_path}']")).to be_present
    end

    it "says when no login method is configured" do
      with_env(EnvHelpers::OIDC_ENV.merge("AUTHENTIK_CLIENT_ID" => nil, "AUTHENTIK_CLIENT_SECRET" => nil)) do
        get login_path, headers: browser_headers
      end

      expect(response.body).to include("No login method is configured.")
      expect(login_page.at_css("form[action='/auth/authentik']")).to be_nil
      expect(login_page.at_css("form[action='#{login_path}']")).to be_nil
    end

    it "escapes the provider name" do
      with_env(EnvHelpers::OIDC_ENV.merge("OIDC_PROVIDER_NAME" => "<script>alert(1)</script>")) do
        get login_path, headers: browser_headers
      end

      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
    end
  end

  describe "POST /login" do
    it "keeps the OIDC form after a failed local login" do
      with_env(EnvHelpers::OIDC_ENV.merge("LOCAL_ADMIN_EMAIL" => "admin@example.com")) do
        post login_path, params: { email: "admin@example.com", password: "nope" }, headers: browser_headers
      end

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Login via Hackerspace")
      expect(response.body).to include("Or local login")
      expect(response.body).to include("Invalid email or password.")
    end

    it "still logs in the local admin while OIDC is configured" do
      with_env(EnvHelpers::OIDC_ENV.merge(
                 "LOCAL_ADMIN_EMAIL" => "admin@example.com",
                 "LOCAL_ADMIN_PASSWORD" => "local-admin-secret",
                 "LOCAL_ADMIN_NAME" => "Local Admin"
               )) do
        post login_path,
             params: { email: "admin@example.com", password: "local-admin-secret" },
             headers: browser_headers
      end

      user = User.find_by!(email: "admin@example.com")
      expect(response).to redirect_to(root_path)
      expect(session[:user_id]).to eq(user.id)
      expect(user).to be_admin
    end

    it "still logs in the local user while OIDC is configured" do
      with_env(EnvHelpers::OIDC_ENV.merge(
                 "LOCAL_USER_EMAIL" => "member@example.com",
                 "LOCAL_USER_PASSWORD" => "local-user-secret"
               )) do
        post login_path,
             params: { email: "member@example.com", password: "local-user-secret" },
             headers: browser_headers
      end

      user = User.find_by!(email: "member@example.com")
      expect(response).to redirect_to(root_path)
      expect(user).not_to be_admin
      expect(session[:user_id]).to eq(user.id)
    end

    it "still logs in a database user while OIDC is configured" do
      user = create(:user)
      with_env(EnvHelpers::OIDC_ENV) { log_in_as(user) }

      expect(response).to redirect_to(root_path)
      expect(session[:user_id]).to eq(user.id)
    end
  end

  describe "Authentik callback" do
    around do |example|
      previous_mode = OmniAuth.config.test_mode
      previous_mock = OmniAuth.config.mock_auth[:authentik]
      OmniAuth.config.test_mode = true
      with_env(EnvHelpers::OIDC_ENV) { example.run }
    ensure
      OmniAuth.config.test_mode = previous_mode
      OmniAuth.config.mock_auth[:authentik] = previous_mock
    end

    def authenticate_as(...)
      OmniAuth.config.mock_auth[:authentik] = authentik_auth_hash(...)
      get "/auth/authentik/callback", headers: browser_headers
    end

    it "accepts only POST for the OIDC request phase" do
      expect(OmniAuth.config.allowed_request_methods).to eq([:post])
    end

    it "does not start OIDC from a GET" do
      get "/auth/authentik", headers: browser_headers

      expect(response).to have_http_status(:not_found)
    end

    it "logs in from the login form POST" do
      OmniAuth.config.mock_auth[:authentik] = authentik_auth_hash(
        email: "member@example.com", groups: ["geowiki-users"]
      )

      post "/auth/authentik", headers: browser_headers
      expect(response).to be_redirect
      expect(response.location).to include("/auth/authentik/callback")

      follow_redirect!(headers: browser_headers)
      user = User.find_by!(email: "member@example.com")
      expect(session[:user_id]).to eq(user.id)
      expect(user).not_to be_admin
    end

    it "logs in an admin group member" do
      authenticate_as(email: "admin@example.com", groups: ["geowiki-admins"])

      user = User.find_by!(email: "admin@example.com")
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("Logged in as admin.")
      expect(session[:user_id]).to eq(user.id)
      expect(user).to be_admin
    end

    it "logs in a normal group member" do
      authenticate_as(email: "member@example.com", name: "Member", groups: ["geowiki-users"])

      user = User.find_by!(email: "member@example.com")
      expect(response).to redirect_to(root_path)
      expect(flash[:notice]).to eq("Logged in successfully.")
      expect(user).not_to be_admin
      expect(session[:user_id]).to eq(user.id)
    end

    it "treats membership in both groups as admin" do
      authenticate_as(email: "both@example.com", groups: ["geowiki-users", "geowiki-admins"])

      expect(User.find_by!(email: "both@example.com")).to be_admin
      expect(session[:user_id]).to be_present
    end

    it "rejects someone who is not in an authorized group" do
      expect do
        authenticate_as(email: "outsider@example.com", groups: ["somewhere-else"])
      end.not_to change(User, :count)

      expect(response).to redirect_to(login_path)
      expect(flash[:alert]).to eq("Your account is not in an authorized group.")
      expect(session[:user_id]).to be_nil
    end

    it "removes admin from a user who lost every authorized group" do
      user = create(:user, :oauth, :admin, email: "admin@example.com", uid: "uid-1")

      authenticate_as(email: "admin@example.com", uid: "uid-1", groups: ["somewhere-else"])

      expect(user.reload).not_to be_admin
      expect(session[:user_id]).to be_nil
      expect(response).to redirect_to(login_path)
    end

    it "demotes an admin who is now only a normal user and still logs them in" do
      user = create(:user, :oauth, :admin, email: "admin@example.com", uid: "uid-1")

      authenticate_as(email: "admin@example.com", uid: "uid-1", groups: ["geowiki-users"])

      expect(user.reload).not_to be_admin
      expect(session[:user_id]).to eq(user.id)
    end

    it "promotes a user who joins the admin group" do
      user = create(:user, :oauth, email: "admin@example.com", uid: "uid-1", name: "Old")

      authenticate_as(email: "admin@example.com", uid: "uid-1", name: "New", groups: ["geowiki-admins"])

      expect(user.reload).to be_admin
      expect(user.name).to eq("New")
      expect(session[:user_id]).to eq(user.id)
    end

    it "links an existing local account with the same email" do
      local = create(:user, email: "member@example.com")

      authenticate_as(email: "member@example.com", uid: "uid-9", groups: ["geowiki-users"])

      expect(local.reload.provider).to eq("authentik")
      expect(local.uid).to eq("uid-9")
      expect(session[:user_id]).to eq(local.id)
      expect(User.where(email: "member@example.com").count).to eq(1)
    end

    it "replaces local admin rights with the Authentik groups" do
      local = create(:user, :admin, email: "admin@example.com")

      authenticate_as(email: "admin@example.com", uid: "uid-3", groups: ["geowiki-users"])

      expect(local.reload).not_to be_admin
      expect(local.provider).to eq("authentik")
      expect(session[:user_id]).to eq(local.id)
    end

    it "does not take over a different Authentik account with the same email" do
      other = create(:user, :oauth, email: "member@example.com", uid: "other-uid")

      authenticate_as(email: "member@example.com", uid: "uid-9", groups: ["geowiki-users"])

      expect(response).to redirect_to(login_path)
      expect(other.reload.uid).to eq("other-uid")
      expect(session[:user_id]).to be_nil
    end

    it "reads a configured group claim" do
      with_env("OIDC_GROUPS_CLAIM" => "wiki-groups") do
        authenticate_as(email: "member@example.com", groups: ["geowiki-users"], claim: "wiki-groups")
      end

      user = User.find_by!(email: "member@example.com")
      expect(user).not_to be_admin
      expect(session[:user_id]).to eq(user.id)
    end

    it "allows any authenticated user when no user group is configured" do
      with_env("OIDC_USER_GROUP" => nil) do
        authenticate_as(email: "member@example.com", groups: [])
      end

      user = User.find_by!(email: "member@example.com")
      expect(user).not_to be_admin
      expect(session[:user_id]).to eq(user.id)
    end

    it "still grants admin from the admin group when no user group is configured" do
      with_env("OIDC_USER_GROUP" => nil) do
        authenticate_as(email: "admin@example.com", groups: ["geowiki-admins"])
      end

      expect(User.find_by!(email: "admin@example.com")).to be_admin
    end

    it "rejects an Authentik profile without an email" do
      expect do
        authenticate_as(email: "", groups: ["geowiki-users"])
      end.not_to change(User, :count)

      expect(response).to redirect_to(login_path)
      expect(flash[:alert]).to include("Email")
    end

    it "sends a missing auth hash back to login" do
      OmniAuth.config.mock_auth[:authentik] = OmniAuth::AuthHash.new(provider: "authentik", uid: nil, info: {})

      get "/auth/authentik/callback", headers: browser_headers

      expect(response).to redirect_to(login_path)
      expect(flash[:alert]).to eq("Authentication failed. Please try again.")
    end

    it "sends provider failures back to login" do
      OmniAuth.config.mock_auth[:authentik] = :access_denied

      get "/auth/authentik/callback", headers: browser_headers

      expect(response).to redirect_to(%r{/auth/failure})
      follow_redirect!(headers: browser_headers)
      expect(response).to redirect_to(login_path)
      follow_redirect!(headers: browser_headers)
      expect(response.body).to include("Authentication failed. Please try again.")
    end
  end
end
