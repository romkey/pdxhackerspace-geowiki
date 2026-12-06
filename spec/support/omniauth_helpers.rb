# frozen_string_literal: true

module OmniauthHelpers
  def authentik_auth_hash(email:, uid: "uid-1", name: "OIDC User", groups: [], claim: nil)
    claim ||= OidcConfig.groups_claim
    OmniAuth::AuthHash.new(
      provider: "authentik",
      uid: uid,
      info: { email: email, name: name, nickname: email },
      extra: {
        raw_info: {
          "sub" => uid,
          "email" => email,
          "name" => name,
          claim => groups,
        },
      }
    )
  end
end
