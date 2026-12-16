class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email_address, null: false
      t.string :password_digest, null: false

      # Two-factor authentication (TOTP). otp_secret is encrypted by Active Record.
      t.string :otp_secret
      t.datetime :otp_enabled_at
      # Time-step of the last accepted code, so the same code can't be replayed
      t.bigint :otp_last_used_at

      t.timestamps
    end
    add_index :users, :email_address, unique: true
  end
end
