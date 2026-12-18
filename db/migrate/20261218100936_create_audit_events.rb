# Append-only history of what staff (or the system) did. Rows are never
# updated or deleted, and tenants/users are never deleted, so the foreign keys
# don't cascade.
class CreateAuditEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_events do |t|
      t.string :action, null: false
      t.references :user, foreign_key: true, index: false   # who did it; nil = system / terminal
      t.string :actor_name, null: false                      # their name at the time
      t.references :tenant, foreign_key: true, index: false # tenant it concerns, if any
      t.string :subject                                      # e.g. a hostname or provider; kept after deletion
      t.jsonb :details, null: false, default: {}             # what changed; never secret values
      t.string :ip_address
      t.string :user_agent
      t.string :request_id
      t.datetime :created_at, null: false
    end

    add_index :audit_events, :created_at
    add_index :audit_events, %i[ tenant_id id ]
    add_index :audit_events, %i[ user_id id ]
    add_index :audit_events, :action
  end
end
