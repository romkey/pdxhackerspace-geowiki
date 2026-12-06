# frozen_string_literal: true

class User < ApplicationRecord
  has_secure_password validations: false

  has_many :map_maintainers, dependent: :destroy
  has_many :maintained_maps, through: :map_maintainers, source: :map

  validates :email, presence: true, uniqueness: true
  validates :password, presence: true, if: -> { provider.blank? && password_digest.blank? }
  validates :password_digest, presence: true, if: -> { provider.blank? }

  scope :local_accounts, -> { where(provider: [nil, ""]) }

  attr_accessor :oidc_groups

  def self.hash_password(unencrypted_password)
    BCrypt::Password.create(unencrypted_password)
  end

  def self.from_omniauth(auth)
    email = omniauth_email(auth)
    user = locate_for_omniauth(auth, email)
    assign_omniauth_attributes(user, auth, email)
    user
  end

  def admin?
    is_admin
  end

  def authorized_via_oidc?
    oidc_groups&.allowed? == true
  end

  # Drops admin on a saved account without keeping other unsaved OIDC changes.
  def revoke_admin!
    return unless persisted?

    reload
    update!(is_admin: false)
  end

  class << self
    private

    def locate_for_omniauth(auth, email)
      uid = auth.uid.to_s
      found = find_by(provider: auth.provider, uid: uid)
      return found if found

      local_match = email.present? ? find_by(email: email) : nil
      return local_match if local_account?(local_match)

      new(provider: auth.provider, uid: uid)
    end

    def local_account?(user)
      user.present? && user.provider.blank?
    end

    def assign_omniauth_attributes(user, auth, email)
      groups = OidcGroups.from_auth(auth)
      user.provider = auth.provider
      user.uid = auth.uid.to_s
      user.email = email
      user.name = omniauth_name(auth, email)
      user.is_admin = groups.admin?
      user.oidc_groups = groups
    end

    def omniauth_email(auth)
      auth.info&.email.to_s.strip.presence
    end

    def omniauth_name(auth, email)
      auth.info&.name.to_s.strip.presence || email
    end
  end
end
