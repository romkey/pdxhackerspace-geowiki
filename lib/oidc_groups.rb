# frozen_string_literal: true

# Group names from an Authentik userinfo claim, and whether they may sign in.
class OidcGroups
  attr_reader :names

  def self.from_auth(auth)
    new(normalize(raw_claim(auth)))
  end

  def initialize(names)
    @names = names
  end

  def admin?
    member?(OidcConfig.admin_group)
  end

  def allowed?
    return true if admin?
    return true if OidcConfig.user_group.blank?

    member?(OidcConfig.user_group)
  end

  class << self
    private

    def raw_claim(auth)
      raw = auth&.extra&.raw_info
      return if raw.blank?

      claim = OidcConfig.groups_claim
      raw.key?(claim) ? raw[claim] : raw[claim.to_sym]
    end

    def normalize(value)
      case value
      when Array
        value.flat_map { |entry| normalize(entry) }.uniq
      when Hash
        name = value["name"] || value[:name]
        name.to_s.strip.presence ? [name.to_s.strip] : []
      when String
        value.split(",").filter_map { |part| part.strip.presence }.uniq
      else
        []
      end
    end
  end

  private

  def member?(group_name)
    name = group_name.to_s.strip
    return false if name.empty?

    names.include?(name)
  end
end
