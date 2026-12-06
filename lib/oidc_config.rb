# frozen_string_literal: true

# Environment-backed OpenID Connect settings for the Authentik provider.
class OidcConfig
  PROVIDER = "authentik"
  DEFAULT_PROVIDER_NAME = "Authentik"
  DEFAULT_GROUPS_CLAIM = "groups"
  DEFAULT_SCOPES = "openid email profile"
  DEFAULT_SITE = "https://authentik.example.com"

  class << self
    def configured?
      client_id.present? && client_secret.present?
    end

    def client_id
      presence("AUTHENTIK_CLIENT_ID")
    end

    def client_secret
      presence("AUTHENTIK_CLIENT_SECRET")
    end

    def site
      presence("AUTHENTIK_SITE") || DEFAULT_SITE
    end

    def provider_name
      presence("OIDC_PROVIDER_NAME") || DEFAULT_PROVIDER_NAME
    end

    def login_label
      "Login via #{provider_name}"
    end

    def request_path
      "/auth/#{PROVIDER}"
    end

    def groups_claim
      presence("OIDC_GROUPS_CLAIM") || DEFAULT_GROUPS_CLAIM
    end

    def admin_group
      presence("OIDC_ADMIN_GROUP")
    end

    def user_group
      presence("OIDC_USER_GROUP")
    end

    def scopes
      presence("OIDC_SCOPES") || DEFAULT_SCOPES
    end

    # Public origin used for the redirect URI behind a TLS-terminating proxy.
    def host
      raw = presence("OIDC_HOST")
      raw&.sub(%r{/+\z}, "")
    end

    private

    def presence(key)
      ENV[key].to_s.strip.presence
    end
  end
end
