# frozen_string_literal: true

require "rails_helper"

RSpec.describe OidcGroups do
  around do |example|
    with_env(EnvHelpers::OIDC_ENV) { example.run }
  end

  def groups_for(value, claim: "groups")
    auth = OmniAuth::AuthHash.new(extra: { raw_info: { claim => value } })
    described_class.from_auth(auth)
  end

  it "treats the admin group as allowed" do
    groups = groups_for(["geowiki-admins"])

    expect(groups).to be_admin
    expect(groups).to be_allowed
  end

  it "treats the user group as a normal user" do
    groups = groups_for(["geowiki-users"])

    expect(groups).not_to be_admin
    expect(groups).to be_allowed
  end

  it "allows an admin who is not in the user group" do
    groups = groups_for(["geowiki-admins", "somewhere-else"])

    expect(groups).to be_admin
    expect(groups).to be_allowed
  end

  it "rejects other groups when a user group is configured" do
    groups = groups_for(["somewhere-else"])

    expect(groups).not_to be_admin
    expect(groups).not_to be_allowed
  end

  it "rejects an empty claim when a user group is configured" do
    expect(groups_for([])).not_to be_allowed
  end

  it "allows everyone when the user group is unset" do
    with_env("OIDC_USER_GROUP" => nil) do
      groups = groups_for([])

      expect(groups).to be_allowed
      expect(groups).not_to be_admin
    end
  end

  it "still recognizes the admin group when the user group is unset" do
    with_env("OIDC_USER_GROUP" => nil) do
      groups = groups_for(["geowiki-admins"])

      expect(groups).to be_admin
      expect(groups).to be_allowed
    end
  end

  it "grants no admins when the admin group is unset" do
    with_env("OIDC_ADMIN_GROUP" => nil) do
      groups = groups_for(["geowiki-admins", "geowiki-users"])

      expect(groups).not_to be_admin
      expect(groups).to be_allowed
    end
  end

  it "strips surrounding whitespace before matching" do
    groups = groups_for([" geowiki-admins "])

    expect(groups).to be_admin
    expect(groups.names).to eq(["geowiki-admins"])
  end

  it "splits a comma-separated claim" do
    groups = groups_for("geowiki-users, geowiki-admins")

    expect(groups).to be_admin
    expect(groups.names).to eq(["geowiki-users", "geowiki-admins"])
  end

  it "keeps spaces inside a single group name" do
    with_env("OIDC_USER_GROUP" => "GeoWiki Users") do
      groups = groups_for(["GeoWiki Users"])

      expect(groups).to be_allowed
      expect(groups).not_to be_admin
    end
  end

  it "reads group objects that have a name" do
    groups = groups_for([{ "name" => " geowiki-users " }, { name: "geowiki-admins" }])

    expect(groups.names).to eq(["geowiki-users", "geowiki-admins"])
    expect(groups).to be_admin
  end

  it "reads a configured claim name" do
    with_env("OIDC_GROUPS_CLAIM" => "wiki-groups") do
      groups = groups_for(["geowiki-users"], claim: "wiki-groups")

      expect(groups).to be_allowed
    end
  end

  it "ignores a missing claim" do
    auth = OmniAuth::AuthHash.new(extra: { raw_info: { "email" => "a@example.com" } })

    expect(described_class.from_auth(auth)).not_to be_allowed
  end

  it "ignores a claim that is not a list or string" do
    expect(groups_for(3)).not_to be_allowed
  end
end
