# frozen_string_literal: true

require "rails_helper"

RSpec.describe OidcConfig do
  it "is configured only when both client credentials are present" do
    with_env("AUTHENTIK_CLIENT_ID" => "id", "AUTHENTIK_CLIENT_SECRET" => "secret") do
      expect(described_class).to be_configured
    end
  end

  it "is not configured when the secret is blank" do
    with_env("AUTHENTIK_CLIENT_ID" => "id", "AUTHENTIK_CLIENT_SECRET" => " ") do
      expect(described_class).not_to be_configured
    end
  end

  it "is not configured when the client id is missing" do
    with_env("AUTHENTIK_CLIENT_ID" => nil, "AUTHENTIK_CLIENT_SECRET" => "secret") do
      expect(described_class).not_to be_configured
    end
  end

  it "builds the login label from the provider name" do
    with_env("OIDC_PROVIDER_NAME" => " Hackerspace ") do
      expect(described_class.login_label).to eq("Login via Hackerspace")
      expect(described_class.request_path).to eq("/auth/authentik")
    end
  end

  it "falls back when the provider name is blank" do
    with_env("OIDC_PROVIDER_NAME" => "   ") do
      expect(described_class.provider_name).to eq("Authentik")
    end
  end

  it "defaults the provider name, claim, scopes, and site" do
    with_env(
      "OIDC_PROVIDER_NAME" => nil,
      "OIDC_GROUPS_CLAIM" => nil,
      "OIDC_SCOPES" => nil,
      "AUTHENTIK_SITE" => nil
    ) do
      expect(described_class.provider_name).to eq("Authentik")
      expect(described_class.groups_claim).to eq("groups")
      expect(described_class.scopes).to eq("openid email profile")
      expect(described_class.site).to eq("https://authentik.example.com")
    end
  end

  it "uses configured scopes and group names" do
    with_env(
      "OIDC_SCOPES" => "openid email profile groups",
      "OIDC_ADMIN_GROUP" => " admins ",
      "OIDC_USER_GROUP" => "users",
      "OIDC_GROUPS_CLAIM" => "wiki-groups"
    ) do
      expect(described_class.scopes).to eq("openid email profile groups")
      expect(described_class.admin_group).to eq("admins")
      expect(described_class.user_group).to eq("users")
      expect(described_class.groups_claim).to eq("wiki-groups")
    end
  end

  it "returns nil group names when they are blank" do
    with_env("OIDC_ADMIN_GROUP" => "  ", "OIDC_USER_GROUP" => nil) do
      expect(described_class.admin_group).to be_nil
      expect(described_class.user_group).to be_nil
    end
  end

  it "strips a trailing slash from the public host" do
    with_env("OIDC_HOST" => "https://geowiki.example.com/") do
      expect(described_class.host).to eq("https://geowiki.example.com")
    end
  end

  it "has no public host when the variable is blank" do
    with_env("OIDC_HOST" => "  ") do
      expect(described_class.host).to be_nil
    end
  end
end
