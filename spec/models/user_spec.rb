# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  around do |example|
    with_env(EnvHelpers::OIDC_ENV) { example.run }
  end

  def auth_for(**)
    authentik_auth_hash(**)
  end

  it "assigns admin from the admin group" do
    user = described_class.from_omniauth(auth_for(email: "a@example.com", groups: ["geowiki-admins"]))

    expect(user).to be_admin
    expect(user).to be_authorized_via_oidc
    expect(user.email).to eq("a@example.com")
    expect(user.provider).to eq("authentik")
    expect(user.uid).to eq("uid-1")
  end

  it "assigns a normal user from the user group" do
    user = described_class.from_omniauth(
      auth_for(email: "a@example.com", name: "Member", groups: ["geowiki-users"])
    )

    expect(user).not_to be_admin
    expect(user).to be_authorized_via_oidc
    expect(user.name).to eq("Member")
  end

  it "refuses groups outside the configured ones" do
    user = described_class.from_omniauth(auth_for(email: "a@example.com", groups: ["other"]))

    expect(user).not_to be_authorized_via_oidc
    expect(user).not_to be_admin
  end

  it "uses the email when Authentik sends no name" do
    user = described_class.from_omniauth(auth_for(email: "a@example.com", name: "  ", groups: ["geowiki-users"]))

    expect(user.name).to eq("a@example.com")
  end

  it "leaves the email blank when Authentik omits it" do
    user = described_class.from_omniauth(auth_for(email: "", groups: ["geowiki-users"]))

    expect(user.email).to be_nil
    expect(user).to be_authorized_via_oidc
  end

  it "reads admin from a comma-separated claim" do
    user = described_class.from_omniauth(auth_for(email: "a@example.com", groups: "geowiki-users, geowiki-admins"))

    expect(user).to be_admin
    expect(user).to be_authorized_via_oidc
  end

  it "reuses a local account with the same email" do
    local = create(:user, email: "a@example.com", name: "Local")
    user = described_class.from_omniauth(
      auth_for(email: "a@example.com", uid: "uid-9", name: "OIDC", groups: ["geowiki-users"])
    )

    expect(user).to eq(local)
    expect(user.provider).to eq("authentik")
    expect(user.uid).to eq("uid-9")
    expect(user.name).to eq("OIDC")
    expect(user).not_to be_admin
  end

  it "does not retarget an Authentik account found only by email" do
    other = create(:user, :oauth, email: "a@example.com", uid: "other-uid")
    user = described_class.from_omniauth(auth_for(email: "a@example.com", uid: "uid-9", groups: ["geowiki-users"]))

    expect(user).not_to eq(other)
    expect(user).to be_new_record
    expect(other.reload.uid).to eq("other-uid")
  end

  it "updates admin status from the latest groups" do
    existing = create(:user, :oauth, :admin, email: "a@example.com", uid: "uid-1")
    user = described_class.from_omniauth(auth_for(email: "a@example.com", uid: "uid-1", groups: ["geowiki-users"]))
    user.save!

    expect(existing.reload).not_to be_admin
    expect(user).to be_authorized_via_oidc
  end

  it "finds an existing Authentik account by provider and uid" do
    existing = create(:user, :oauth, email: "old@example.com", uid: "uid-1", name: "Old")
    user = described_class.from_omniauth(
      auth_for(email: "new@example.com", uid: "uid-1", name: "New", groups: ["geowiki-admins"])
    )

    expect(user).to eq(existing)
    expect(user.email).to eq("new@example.com")
    expect(user.name).to eq("New")
    expect(user).to be_admin
  end

  describe "#revoke_admin!" do
    it "clears admin on a saved user and discards unsaved profile edits" do
      user = create(:user, :oauth, :admin, email: "a@example.com", uid: "uid-1")
      user.email = "changed@example.com"

      user.revoke_admin!

      expect(user.reload).not_to be_admin
      expect(user.email).to eq("a@example.com")
    end

    it "does nothing for a new record" do
      user = described_class.new(email: "a@example.com", is_admin: true)

      expect { user.revoke_admin! }.not_to change(described_class, :count)
      expect(user.is_admin).to be(true)
    end
  end
end
