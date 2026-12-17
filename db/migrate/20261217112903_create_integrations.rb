class CreateIntegrations < ActiveRecord::Migration[8.1]
  def change
    create_table :integrations do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      # Key from IntegrationProvider::CATALOG, e.g. "razorpay"
      t.string :provider, null: false
      t.boolean :enabled, null: false, default: true

      # Non-secret configuration, shown in the console (e.g. Razorpay key ID)
      t.jsonb :settings, null: false, default: {}
      # Secret keys as JSON, encrypted by Active Record; never shown again after saving
      t.text :credentials
      t.datetime :credentials_updated_at
      t.references :credentials_updated_by, foreign_key: { to_table: :users }

      t.timestamps
    end
    add_index :integrations, [ :tenant_id, :provider ], unique: true
    add_index :integrations, :provider
  end
end
