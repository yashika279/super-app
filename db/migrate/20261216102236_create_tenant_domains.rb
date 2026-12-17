class CreateTenantDomains < ActiveRecord::Migration[8.1]
  def change
    create_table :tenant_domains do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      # Lowercase host only, e.g. "shop.example.com" (no scheme, port or path)
      t.string :hostname, null: false
      t.boolean :primary, null: false, default: false

      t.timestamps
    end
    # A hostname can only ever point at one tenant
    add_index :tenant_domains, :hostname, unique: true
    add_index :tenant_domains, :tenant_id
    # At most one primary domain per tenant
    add_index :tenant_domains, :tenant_id, unique: true, where: '"primary"', name: "index_tenant_domains_one_primary"
  end
end
