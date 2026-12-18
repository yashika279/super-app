# Apps that may read tenant config from /api/v1 (e.g. the store app). Only a
# SHA-256 digest of each token is stored; revoked clients are kept for history.
class CreateApiClients < ActiveRecord::Migration[8.1]
  def change
    create_table :api_clients do |t|
      t.string :name, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.string :token_hint, null: false # last 4 characters, to tell tokens apart
      t.references :created_by, foreign_key: { to_table: :users }
      t.datetime :last_used_at
      t.string :last_used_ip
      t.datetime :revoked_at
      t.references :revoked_by, foreign_key: { to_table: :users }
      t.timestamps
    end
  end
end
