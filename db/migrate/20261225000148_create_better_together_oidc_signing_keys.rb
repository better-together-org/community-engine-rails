# frozen_string_literal: true

# Per-platform keys that sign OpenID Connect ID tokens. A platform has one active key.
class CreateBetterTogetherOidcSigningKeys < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_oidc_signing_keys)

    create_bt_table :oidc_signing_keys do |t|
      t.string :kid, null: false
      t.string :algorithm, null: false, default: 'RS256'
      t.text :private_key
      t.string :status, null: false, default: 'active'
      t.datetime :activated_at
      t.datetime :superseded_at
      t.bt_references :platform, null: false, index: { name: 'idx_bt_oidc_signing_keys_platform' }
    end

    add_index :better_together_oidc_signing_keys, :kid, unique: true, name: 'idx_bt_oidc_signing_keys_kid'
    add_index :better_together_oidc_signing_keys, :platform_id,
              unique: true, where: "status = 'active'", name: 'idx_bt_oidc_signing_keys_one_active'
  end

  def down
    drop_table :better_together_oidc_signing_keys if table_exists?(:better_together_oidc_signing_keys)
  end
end
