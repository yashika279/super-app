# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_18_104718) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "api_clients", force: :cascade do |t|
    t.string "name", null: false
    t.string "token_digest", null: false
    t.string "token_hint", null: false
    t.bigint "created_by_id"
    t.datetime "last_used_at"
    t.string "last_used_ip"
    t.datetime "revoked_at"
    t.bigint "revoked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_api_clients_on_created_by_id"
    t.index ["revoked_by_id"], name: "index_api_clients_on_revoked_by_id"
    t.index ["token_digest"], name: "index_api_clients_on_token_digest", unique: true
  end

  create_table "audit_events", force: :cascade do |t|
    t.string "action", null: false
    t.bigint "user_id"
    t.string "actor_name", null: false
    t.bigint "tenant_id"
    t.string "subject"
    t.jsonb "details", default: {}, null: false
    t.string "ip_address"
    t.string "user_agent"
    t.string "request_id"
    t.datetime "created_at", null: false
    t.index ["action"], name: "index_audit_events_on_action"
    t.index ["created_at"], name: "index_audit_events_on_created_at"
    t.index ["tenant_id", "id"], name: "index_audit_events_on_tenant_id_and_id"
    t.index ["user_id", "id"], name: "index_audit_events_on_user_id_and_id"
  end

  create_table "integrations", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "provider", null: false
    t.boolean "enabled", default: true, null: false
    t.jsonb "settings", default: {}, null: false
    t.text "credentials"
    t.datetime "credentials_updated_at"
    t.bigint "credentials_updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["credentials_updated_by_id"], name: "index_integrations_on_credentials_updated_by_id"
    t.index ["provider"], name: "index_integrations_on_provider"
    t.index ["tenant_id", "provider"], name: "index_integrations_on_tenant_id_and_provider", unique: true
  end

  create_table "recovery_codes", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "code_digest", null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "code_digest"], name: "index_recovery_codes_on_user_id_and_code_digest", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tenant_domains", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "hostname", null: false
    t.boolean "primary", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hostname"], name: "index_tenant_domains_on_hostname", unique: true
    t.index ["tenant_id"], name: "index_tenant_domains_on_tenant_id"
    t.index ["tenant_id"], name: "index_tenant_domains_one_primary", unique: true, where: "\"primary\""
  end

  create_table "tenants", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "database_name", null: false
    t.string "status", default: "pending", null: false
    t.text "status_reason"
    t.datetime "status_changed_at"
    t.bigint "status_changed_by_id"
    t.string "owner_name", null: false
    t.string "owner_email", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["database_name"], name: "index_tenants_on_database_name", unique: true
    t.index ["slug"], name: "index_tenants_on_slug", unique: true
    t.index ["status"], name: "index_tenants_on_status"
    t.index ["status_changed_by_id"], name: "index_tenants_on_status_changed_by_id"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'provisioning'::character varying, 'active'::character varying, 'suspended'::character varying, 'deactivated'::character varying, 'archived'::character varying]::text[])", name: "tenants_status_valid"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "otp_secret"
    t.datetime "otp_enabled_at"
    t.bigint "otp_last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "api_clients", "users", column: "created_by_id"
  add_foreign_key "api_clients", "users", column: "revoked_by_id"
  add_foreign_key "audit_events", "tenants"
  add_foreign_key "audit_events", "users"
  add_foreign_key "integrations", "tenants"
  add_foreign_key "integrations", "users", column: "credentials_updated_by_id"
  add_foreign_key "recovery_codes", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "tenant_domains", "tenants"
  add_foreign_key "tenants", "users", column: "status_changed_by_id"
end
