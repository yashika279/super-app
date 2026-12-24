# A client store. Each tenant gets its own database in the store app (named
# after the slug) and one or more domains that point at it.
class Tenant < ApplicationRecord
  STATUSES = %w[pending provisioning active suspended deactivated archived].freeze

  # Allowed status changes. A new store only goes live through provisioning
  # ("Set up store": ProvisionTenantJob creates its database and owner
  # account), which ends in active, or back in pending if it failed.
  TRANSITIONS = {
    "pending" => %w[provisioning],
    "provisioning" => %w[active pending],
    "active" => %w[suspended deactivated],
    "suspended" => %w[active deactivated],
    "deactivated" => %w[active archived],
    "archived" => []
  }.freeze
  SYSTEM_ONLY_STATUSES = %w[provisioning pending].freeze
  SETUP_FAILED_PREFIX = "Setup failed: ".freeze
  REASON_REQUIRED = %w[suspended deactivated archived].freeze

  SLUG_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
  SLUG_LENGTH = 3..40
  # Would clash with platform or infrastructure hostnames
  RESERVED_SLUGS = %w[admin api app assets cdn console help mail platform static status store support www].freeze

  enum :status, STATUSES.index_by(&:itself), validate: true

  belongs_to :status_changed_by, class_name: "User", optional: true
  has_many :domains, -> { order(primary: :desc, hostname: :asc) }, class_name: "TenantDomain", inverse_of: :tenant
  has_one :primary_domain, -> { where(primary: true) }, class_name: "TenantDomain", inverse_of: :tenant
  has_many :integrations, -> { ordered }, inverse_of: :tenant
  has_many :audit_events # the activity log; kept forever, like the tenant

  # The store's database is named after these, so they never change
  attr_readonly :slug, :database_name

  normalizes :slug, with: ->(slug) { slug.strip.downcase }
  normalizes :owner_email, with: ->(email) { email.strip.downcase }

  # Fields whose changes the activity log shows as "Edited tenant details"
  AUDITED_ATTRIBUTES = %w[name owner_name owner_email notes].freeze

  before_validation :fill_in_slug, :fill_in_database_name, on: :create
  after_create :audit_created # before add_default_domain, so the log reads in order
  after_create :add_default_domain
  after_update :audit_updated

  validates :name, :owner_name, presence: true
  validates :owner_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :slug, presence: true, uniqueness: true, length: { in: SLUG_LENGTH },
                   format: { with: SLUG_FORMAT, message: "can only use lowercase letters, numbers and single dashes" },
                   exclusion: { in: RESERVED_SLUGS, message: "is reserved" }
  validates :database_name, presence: true, uniqueness: true
  validate :default_hostname_available, on: :create
  validate :starts_pending, on: :create
  validate :status_change_allowed, on: :update, if: :status_changed?
  validates :status_reason, presence: { message: "is required for this status" },
                            if: -> { status_changed? && REASON_REQUIRED.include?(status) }

  scope :search, ->(query) {
    like = "%#{sanitize_sql_like(query.to_s.strip.downcase)}%"
    hostnames = TenantDomain.where(TenantDomain.arel_table[:hostname].matches(like)).select(:tenant_id)
    where(arel_table[:name].matches(like)).or(where(arel_table[:slug].matches(like))).or(where(id: hostnames))
  }

  def self.slug_from(name)
    name.to_s.parameterize.first(SLUG_LENGTH.max).delete_suffix("-")
  end

  def to_param
    slug
  end

  def default_hostname
    "#{slug}.#{Rails.configuration.x.store_base_domain}"
  end

  # Status changes staff can make from the console right now.
  def manual_status_changes
    TRANSITIONS.fetch(status) - SYSTEM_ONLY_STATUSES
  end

  # Staff pressed "Set up store". Locked, so two clicks start one job.
  def start_provisioning!(by:)
    with_lock do
      next false unless pending?

      change_status!("provisioning", reason: nil, by: by)
    end
  end

  def finish_provisioning!
    change_status!("active", reason: nil, by: nil)
  end

  def provisioning_failed!(message)
    change_status!("pending", reason: "#{SETUP_FAILED_PREFIX}#{message}".truncate(500), by: nil)
  end

  def setup_failed?
    pending? && status_reason.to_s.start_with?(SETUP_FAILED_PREFIX)
  end

  def change_status!(new_status, reason:, by:)
    self.status = new_status
    self.status_reason = reason.presence
    self.status_changed_at = Time.current
    self.status_changed_by = by
    save!
  end

  private
    def fill_in_slug
      self.slug = self.class.slug_from(name) if slug.blank?
    end

    def fill_in_database_name
      self.database_name = "store_#{slug.tr("-", "_")}" if slug.present?
    end

    def audit_created
      AuditEvent.record!("tenant.created", tenant: self, subject: name, details: { "slug" => slug })
    end

    def audit_updated
      if saved_change_to_status?
        from, to = saved_change_to_status
        AuditEvent.record!("tenant.status_changed", tenant: self, subject: name,
                           details: { "from" => from, "to" => to, "reason" => status_reason }.compact)
      end

      changes = saved_changes.slice(*AUDITED_ATTRIBUTES)
      return if changes.empty?

      AuditEvent.record!("tenant.updated", tenant: self, subject: name,
                         details: { "changes" => AuditEvent.changes_for(self, changes) })
    end

    def add_default_domain
      domains.create!(hostname: default_hostname, primary: true)
    end

    def default_hostname_available
      return if slug.blank?

      errors.add(:slug, "gives #{default_hostname}, which another tenant already uses") if TenantDomain.exists?(hostname: default_hostname)
    end

    def starts_pending
      errors.add(:status, "must start as pending") unless pending?
    end

    def status_change_allowed
      from, to = status_change_to_be_saved
      return if TRANSITIONS.fetch(from, []).include?(to)

      errors.add(:status, "can't change from #{from} to #{to}")
    end
end
