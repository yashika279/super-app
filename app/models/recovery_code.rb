# One-time backup code for signing in without the authenticator app.
# Only a SHA-256 digest is stored; the codes are random enough (50 bits)
# that a plain hash can't be reversed by guessing.
class RecoveryCode < ApplicationRecord
  COUNT = 10

  belongs_to :user

  scope :unused, -> { where(used_at: nil) }

  def self.generate_codes
    # 10 base32 characters = 50 random bits, shown as "abcde-fghij"
    Array.new(COUNT) { ROTP::Base32.random(10).downcase.first(10).scan(/.{5}/).join("-") }
  end

  # Case, spaces and dashes don't matter when typing a code in.
  def self.digest(code)
    Digest::SHA256.hexdigest(code.to_s.downcase.gsub(/[^a-z0-9]/, ""))
  end
end
