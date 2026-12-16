# A platform staff member. There is no public sign-up: accounts are created
# with `bin/rails staff:create`, and every account must use two-factor codes.
class User < ApplicationRecord
  OTP_ISSUER = "Platform Console".freeze
  # Accept the previous 30-second code too, for clock skew and slow typing.
  OTP_DRIFT_SECONDS = 30
  MIN_PASSWORD_LENGTH = 12

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :recovery_codes, dependent: :delete_all

  encrypts :otp_secret

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: MIN_PASSWORD_LENGTH }, allow_nil: true

  def two_factor_enabled?
    otp_enabled_at.present?
  end

  # Secret shown as a QR code while setting up 2FA. Kept until the user
  # confirms it, so reloading the setup page doesn't invalidate a scan.
  def prepare_two_factor!
    raise "two-factor is already enabled" if two_factor_enabled?

    update!(otp_secret: ROTP::Base32.random) if otp_secret.blank?
  end

  def otp_provisioning_uri
    totp.provisioning_uri(email_address)
  end

  # Confirms setup with a first valid code. Returns the new recovery codes,
  # or nil if the code is wrong.
  def enable_two_factor!(code)
    return if two_factor_enabled? || !verify_otp(code)

    transaction do
      update!(otp_enabled_at: Time.current)
      regenerate_recovery_codes!
    end
  end

  # True once per valid code: an accepted code (or an older one) can't be reused.
  def verify_otp(code)
    return false if otp_secret.blank?

    timestep = totp.verify(code.to_s.gsub(/\s+/, ""), drift_behind: OTP_DRIFT_SECONDS, after: otp_last_used_at)
    return false unless timestep

    # Conditional update so two simultaneous requests can't both use the same code
    claimed = self.class.where(id: id)
                        .where("otp_last_used_at IS NULL OR otp_last_used_at < ?", timestep)
                        .update_all(otp_last_used_at: timestep)
    self.otp_last_used_at = timestep if claimed == 1
    claimed == 1
  end

  # True once per recovery code.
  def consume_recovery_code(code)
    recovery_codes.unused
                  .where(code_digest: RecoveryCode.digest(code))
                  .update_all(used_at: Time.current) == 1
  end

  # Replaces all recovery codes and returns the new plain codes (shown once).
  def regenerate_recovery_codes!
    codes = RecoveryCode.generate_codes

    transaction do
      recovery_codes.delete_all
      codes.each { |code| recovery_codes.create!(code_digest: RecoveryCode.digest(code)) }
    end

    codes
  end

  # Lost authenticator: the user sets up 2FA again at their next sign-in.
  def reset_two_factor!
    transaction do
      recovery_codes.delete_all
      sessions.destroy_all
      update!(otp_secret: nil, otp_enabled_at: nil, otp_last_used_at: nil)
    end
  end

  private
    def totp
      ROTP::TOTP.new(otp_secret, issuer: OTP_ISSUER)
    end
end
