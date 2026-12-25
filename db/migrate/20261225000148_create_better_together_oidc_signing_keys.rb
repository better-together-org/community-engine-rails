# frozen_string_literal: true

# Per-platform keys that sign OpenID Connect ID tokens. A platform has one active key.
class CreateBetterTogetherOidcSigningKeys < ActiveRecord::Migration[7.2]
  def up
    create_keys_table unless table_exists?(:better_together_oidc_signing_keys)
    add_unique_index(:kid, name: 'idx_bt_oidc_signing_keys_kid')
    add_unique_index(:platform_id, name: 'idx_bt_oidc_signing_keys_one_active', where: "status = 'active'")
  end

  def down
    drop_table :better_together_oidc_signing_keys if table_exists?(:better_together_oidc_signing_keys)
  end

  private

  def create_keys_table
    create_bt_table :oidc_signing_keys do |t|
      t.string :kid, null: false
      t.string :algorithm, null: false, default: 'RS256'
      t.text :private_key
      t.jsonb :public_key, null: false, default: {}
      t.string :status, null: false, default: 'active'
      t.datetime :activated_at
      t.datetime :superseded_at
      t.bt_references :platform, null: false, index: { name: 'idx_bt_oidc_signing_keys_platform' }
    end
  end

  def add_unique_index(column, name:, **)
    return if index_name_exists?(:better_together_oidc_signing_keys, name)

    add_index(:better_together_oidc_signing_keys, column, unique: true, name:, **)
  end
end
