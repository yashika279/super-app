class Session < ApplicationRecord
  # Staff must sign in again (password + code) at least this often.
  LIFETIME = 12.hours

  belongs_to :user

  scope :active, -> { where(created_at: LIFETIME.ago..) }
end
