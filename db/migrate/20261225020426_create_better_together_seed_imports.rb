# frozen_string_literal: true

# One seed packet import into a platform: where the archive is kept, how far it got and why it failed.
class CreateBetterTogetherSeedImports < ActiveRecord::Migration[7.1]
  def up
    return if table_exists?(:better_together_seed_imports)

    create_bt_table :seed_imports do |t|
      t.string :status, null: false, default: 'staged'
      t.string :filename
      t.string :storage_key
      t.string :service_name
      t.bigint :byte_size
      t.jsonb :report, null: false, default: {}
      t.text :failure_reason
      t.bt_references :confirmer, target_table: :better_together_people, null: true, fk_options: { on_delete: :nullify }
      t.bt_references :platform, null: false,
                                 index: { name: 'index_better_together_seed_imports_on_platform_id' }
    end
  end

  def down
    drop_table :better_together_seed_imports if table_exists?(:better_together_seed_imports)
  end
end
