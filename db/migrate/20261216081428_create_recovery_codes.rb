class CreateRecoveryCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :recovery_codes do |t|
      t.references :user, null: false, foreign_key: true, index: false
      # SHA-256 of the code; the plain code is only ever shown once
      t.string :code_digest, null: false
      t.datetime :used_at

      t.timestamps
    end
    add_index :recovery_codes, [ :user_id, :code_digest ], unique: true
  end
end
