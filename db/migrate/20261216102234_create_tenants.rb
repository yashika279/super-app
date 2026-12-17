class CreateTenants < ActiveRecord::Migration[8.1]
  STATUSES = %w[pending provisioning active suspended deactivated archived].freeze

  def change
    create_table :tenants do |t|
      t.string :name, null: false
      # Fixed at creation: the store database and default subdomain are named after it
      t.string :slug, null: false
      t.string :database_name, null: false

      t.string :status, null: false, default: "pending"
      t.text :status_reason
      t.datetime :status_changed_at
      t.references :status_changed_by, foreign_key: { to_table: :users }

      # Store owner; becomes the tenant's first admin when the store is provisioned
      t.string :owner_name, null: false
      t.string :owner_email, null: false

      t.text :notes

      t.timestamps
    end
    add_index :tenants, :slug, unique: true
    add_index :tenants, :database_name, unique: true
    add_index :tenants, :status
    add_check_constraint :tenants, "status IN (#{STATUSES.map { |s| "'#{s}'" }.join(", ")})", name: "tenants_status_valid"
  end
end
