# frozen_string_literal: true

module EnvHelpers
  # Deterministic Authentik settings. Local account variables are cleared so
  # examples opt in to them explicitly.
  OIDC_ENV = {
    "AUTHENTIK_CLIENT_ID" => "test-client-id",
    "AUTHENTIK_CLIENT_SECRET" => "test-client-secret",
    "AUTHENTIK_SITE" => "https://authentik.example.test",
    "OIDC_PROVIDER_NAME" => "Hackerspace",
    "OIDC_GROUPS_CLAIM" => "groups",
    "OIDC_ADMIN_GROUP" => "geowiki-admins",
    "OIDC_USER_GROUP" => "geowiki-users",
    "OIDC_SCOPES" => nil,
    "OIDC_HOST" => nil,
    "LOCAL_ADMIN_EMAIL" => nil,
    "LOCAL_ADMIN_PASSWORD" => nil,
    "LOCAL_ADMIN_NAME" => nil,
    "LOCAL_USER_EMAIL" => nil,
    "LOCAL_USER_PASSWORD" => nil,
    "LOCAL_USER_NAME" => nil,
  }.freeze

  def with_env(overrides)
    originals = overrides.keys.index_with { |key| ENV.fetch(key, nil) }
    overrides.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
    yield
  ensure
    originals.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
  end
end
