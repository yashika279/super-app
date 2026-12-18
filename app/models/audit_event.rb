# One line in the activity log: who did what, to which tenant, and when.
#
# Append-only: a saved event can't be changed or destroyed. Details hold the
# changed fields as { "Label" => [old, new] }; secret values are never stored,
# only the names of the secrets that changed.
class AuditEvent < ApplicationRecord
  # Every action, with how the log describes it.
  ACTIONS = {
    "tenant.created" => "Added tenant",
    "tenant.updated" => "Edited tenant details",
    "tenant.status_changed" => "Changed tenant status",
    "domain.added" => "Added domain",
    "domain.removed" => "Removed domain",
    "domain.made_primary" => "Made domain primary",
    "integration.added" => "Added integration",
    "integration.updated" => "Changed integration",
    "integration.removed" => "Removed integration",
    "auth.signed_in" => "Signed in",
    "auth.signed_out" => "Signed out",
    "auth.sign_in_failed" => "Failed sign-in",
    "auth.two_factor_enabled" => "Set up two-factor sign-in",
    "auth.recovery_codes_regenerated" => "Made new recovery codes",
    "staff.created" => "Created staff account",
    "staff.password_reset" => "Reset staff password",
    "staff.two_factor_reset" => "Reset staff two-factor",
    "api_client.created" => "Created API client",
    "api_client.revoked" => "Revoked API client"
  }.freeze

  # Filters on the activity page.
  CATEGORIES = {
    "tenants" => %w[tenant. domain.],
    "integrations" => %w[integration.],
    "sign_ins" => %w[auth. staff.],
    "api" => %w[api_client.]
  }.freeze

  MAX_VALUE_LENGTH = 300

  belongs_to :user, optional: true
  belongs_to :tenant, optional: true

  validates :action, inclusion: { in: ACTIONS.keys }
  validates :actor_name, presence: true

  scope :newest_first, -> { order(id: :desc) }
  scope :in_category, ->(category) {
    prefixes = CATEGORIES.fetch(category)
    where(prefixes.map { arel_table[:action].matches("#{sanitize_sql_like(it)}%") }.inject(:or))
  }

  # Records an event with the current request's actor, IP and request id.
  def self.record!(action, tenant: nil, subject: nil, details: {}, user: Current.user, actor_name: nil)
    create!(
      action: action,
      tenant: tenant,
      subject: subject,
      details: details,
      user: user,
      actor_name: actor_name || user&.name || Current.actor_name || "System",
      ip_address: Current.ip_address,
      user_agent: Current.user_agent&.first(255),
      request_id: Current.request_id
    )
  end

  # { "Label" => [old, new] } for an Active Record saved_changes-style hash.
  def self.changes_for(model, changes)
    changes.to_h { |attribute, (old, new)| [ model.class.human_attribute_name(attribute), [ clip(old), clip(new) ] ] }
  end

  def self.clip(value)
    value.is_a?(String) ? value.truncate(MAX_VALUE_LENGTH) : value
  end

  def readonly?
    persisted? || super
  end

  def description
    ACTIONS.fetch(action, action)
  end

  def changes_list
    details.fetch("changes", {})
  end
end
