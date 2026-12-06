# frozen_string_literal: true

require_relative "../../lib/omniauth/strategies/authentik"
require_relative "../../lib/oidc_config"
require_relative "../../lib/oidc_groups"

# POST only, so the login form's CSRF token is required (CVE-2015-9284).
OmniAuth.config.allowed_request_methods = [:post]

host = OidcConfig.host
OmniAuth.config.full_host = host if host

Rails.application.config.middleware.use OmniAuth::Builder do
  if OidcConfig.configured?
    provider :authentik,
             OidcConfig.client_id,
             OidcConfig.client_secret,
             {
               client_options: {
                 site: OidcConfig.site,
                 authorize_url: "/application/o/authorize/",
                 token_url: "/application/o/token/",
                 userinfo_url: "/application/o/userinfo/",
               },
               scope: OidcConfig.scopes,
             }
  end
end
