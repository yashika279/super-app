# A tenant's connection to a third-party service (see IntegrationProvider).
#
# Secrets live in the encrypted `credentials` column as JSON. They are
# write-only in the console: views only ever get masked hints, and a blank
# secret field on a form means "keep the saved value".
class Integration < ApplicationRecord
  MASK = "••••".freeze

  belongs_to :tenant, touch: true # bumps the tenant's config version for the store API
  belongs_to :credentials_updated_by, class_name: "User", optional: true

  encrypts :credentials

  scope :ordered, -> { order(:provider) }

  # Only setting fields the provider defines are kept; values are stripped.
  before_validation :clean_settings

  validates :provider, inclusion: { in: IntegrationProvider.keys }, uniqueness: { scope: :tenant_id }
  validate :fields_valid, if: :provider_info

  after_create { audit("integration.added") }
  after_update { audit("integration.updated") }
  after_destroy { AuditEvent.record!("integration.removed", tenant: tenant, subject: provider_name) }

  def to_param
    provider
  end

  def provider_info
    IntegrationProvider.find(provider)
  end

  # Merges new secrets in; blank values keep what is saved.
  def assign_secrets(values, by:)
    allowed = provider_info&.secret_fields&.map(&:key) || []
    changes = values.to_h.stringify_keys.slice(*allowed).transform_values { |v| v.to_s.strip }.compact_blank
    changes = changes.reject { |key, value| secrets[key] == value }
    return if changes.empty?

    @changed_secret_keys = changed_secret_keys | changes.keys
    self.credentials = secrets.merge(changes).to_json
    self.credentials_updated_at = Time.current
    self.credentials_updated_by = by
    @secrets = nil
  end

  def secret_present?(key)
    secrets[key.to_s].present?
  end

  # "•••• 4f2a" for long secrets; short ones reveal nothing.
  def masked_secret(key)
    value = secrets[key.to_s].to_s
    return if value.empty?

    value.length >= 16 ? "#{MASK} #{value.last(4)}" : MASK
  end

  def complete?
    provider_info.fields.select(&:required).all? { |field| field_value(field).present? }
  end

  # Razorpay/Stripe test keys contain "_test_".
  def test_mode?
    settings.values.any? { |value| value.to_s.include?("_test_") }
  end

  # For the store config API only (TenantConfig); includes decrypted secrets.
  def store_config
    { settings: settings, secrets: secrets, test_mode: test_mode? }
  end

  def inspect
    "#<#{self.class.name} id: #{id.inspect}, tenant_id: #{tenant_id.inspect}, provider: #{provider.inspect}, enabled: #{enabled.inspect}>"
  end

  private
    def changed_secret_keys
      @changed_secret_keys ||= []
    end

    # The log gets labels of changed settings and of secrets that were set or
    # replaced, never secret values.
    def audit(action)
      details = {}
      changes = saved_changes.slice("enabled").transform_keys { "Enabled" }
      changes.merge!(setting_changes) if saved_change_to_settings?
      details["changes"] = changes if changes.any?
      details["secrets_changed"] = changed_secret_keys.map { |key| field_label(key) } if changed_secret_keys.any?
      @changed_secret_keys = nil

      return if details.empty? && action == "integration.updated"

      AuditEvent.record!(action, tenant: tenant, subject: provider_name, details: details)
    end

    def provider_name
      provider_info&.name || provider
    end

    def setting_changes
      old, new = saved_change_to_settings.map(&:to_h)
      (old.keys | new.keys).filter_map do |key|
        [ field_label(key), [ AuditEvent.clip(old[key]), AuditEvent.clip(new[key]) ] ] if old[key] != new[key]
      end.to_h
    end

    def field_label(key)
      provider_info&.fields&.find { it.key == key }&.label || key
    end

    # Decrypted secrets; never sent to views (see #store_config for the API).
    def secrets
      @secrets ||= credentials.present? ? JSON.parse(credentials) : {}
    end

    def field_value(field)
      field.secret ? secrets[field.key] : settings[field.key]
    end

    def clean_settings
      allowed = provider_info&.setting_fields&.map(&:key) || []
      self.settings = settings.to_h.slice(*allowed).transform_values { |v| v.to_s.strip }.compact_blank
    end

    def fields_valid
      provider_info.fields.each do |field|
        value = field_value(field)
        if value.blank?
          errors.add(:base, "#{field.label} is required") if field.required
        elsif field.format && !field.secret && !value.match?(field.format)
          errors.add(:base, "#{field.label} #{field.format_message}")
        end
      end
    end
end
