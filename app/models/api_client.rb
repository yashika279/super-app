# An app allowed to read tenant config from /api/v1, such as the store app.
#
# The token is shown once when the client is created; only its SHA-256 digest
# is stored. To rotate, create a new client, switch the app to it, then revoke
# the old one.
class ApiClient < ApplicationRecord
  TOKEN_PREFIX = "plat_".freeze
  # Writing last_used_* on every request would be wasted work
  USAGE_UPDATE_INTERVAL = 5.minutes

  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :revoked_by, class_name: "User", optional: true

  attr_reader :token # only set right after .issue!

  validates :name, presence: true, length: { maximum: 80 }

  scope :active, -> { where(revoked_at: nil) }
  scope :ordered, -> { order(Arel.sql("revoked_at IS NOT NULL"), :name) }

  def self.digest(token)
    OpenSSL::Digest::SHA256.hexdigest(token.to_s)
  end

  # Creates a client and returns it with #token set (the only time it's known).
  def self.issue!(name:, by:)
    token = TOKEN_PREFIX + SecureRandom.base58(40)
    create!(name: name, created_by: by, token_digest: digest(token), token_hint: token.last(4)).tap do |client|
      client.instance_variable_set(:@token, token)
    end
  end

  def self.authenticate(token)
    return if token.blank? || !token.start_with?(TOKEN_PREFIX)

    active.find_by(token_digest: digest(token))
  end

  def revoked?
    revoked_at.present?
  end

  def revoke!(by:)
    update!(revoked_at: Time.current, revoked_by: by) unless revoked?
  end

  def record_use!(ip)
    return if last_used_at&.after?(USAGE_UPDATE_INTERVAL.ago)

    update_columns(last_used_at: Time.current, last_used_ip: ip)
  end

  def masked_token
    "#{TOKEN_PREFIX}••••#{token_hint}"
  end

  def inspect
    "#<#{self.class.name} id: #{id.inspect}, name: #{name.inspect}, revoked_at: #{revoked_at.inspect}>"
  end
end
