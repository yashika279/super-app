# A hostname that serves a tenant's store, e.g. "shop.example.com".
class TenantDomain < ApplicationRecord
  # Two or more DNS labels: letters, digits and inner dashes, max 63 characters each.
  LABEL = /[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?/
  HOSTNAME_FORMAT = /\A(?=.{1,253}\z)#{LABEL}(?:\.#{LABEL})+\z/

  belongs_to :tenant, touch: true # bumps the tenant's config version for the store API

  # Accepts pasted URLs: "https://Shop.Example.com:443/path" -> "shop.example.com"
  normalizes :hostname, with: ->(value) {
    value.strip.downcase
         .sub(%r{\A[a-z][a-z0-9+.-]*://}, "")
         .split(%r{[/?#]}).first.to_s
         .sub(/:\d+\z/, "")
         .delete_suffix(".")
  }

  validates :hostname, presence: true,
                       uniqueness: { message: "is already used by a tenant" },
                       format: { with: HOSTNAME_FORMAT, message: "is not a valid domain name" }

  before_destroy :keep_primary

  after_create { audit("domain.added") }
  after_update { audit("domain.made_primary") if saved_change_to_primary?(to: true) }
  after_destroy { audit("domain.removed") }

  def make_primary!
    transaction do
      tenant.domains.where(primary: true).where.not(id: id).update_all(primary: false, updated_at: Time.current)
      update!(primary: true)
    end
  end

  private
    def audit(action)
      AuditEvent.record!(action, tenant: tenant, subject: hostname)
    end

    def keep_primary
      return unless primary?

      errors.add(:base, "The primary domain can't be removed; make another domain primary first.")
      throw :abort
    end
end
