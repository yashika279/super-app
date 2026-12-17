# A tenant's connection to a third-party service (see IntegrationProvider).
#
# Secrets live in the encrypted `credentials` column as JSON. They are
# write-only in the console: views only ever get masked hints, and a blank
# secret field on a form means "keep the saved value".
class Integration < ApplicationRecord
  MASK = "••••".freeze

  belongs_to :tenant
  belongs_to :credentials_updated_by, class_name: "User", optional: true

  encrypts :credentials

  scope :ordered, -> { order(:provider) }

  # Only setting fields the provider defines are kept; values are stripped.
  before_validation :clean_settings

  validates :provider, inclusion: { in: IntegrationProvider.keys }, uniqueness: { scope: :tenant_id }
  validate :fields_valid, if: :provider_info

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
    return if changes.empty? || changes.all? { |key, value| secrets[key] == value }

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

  def inspect
    "#<#{self.class.name} id: #{id.inspect}, tenant_id: #{tenant_id.inspect}, provider: #{provider.inspect}, enabled: #{enabled.inspect}>"
  end

  private
    # Decrypted secrets; server-side only (the store config API in step 8).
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
