# frozen_string_literal: true

class CreateBetterTogetherBroadcasts < ActiveRecord::Migration[7.2]
  def up
    return if table_exists?(:better_together_broadcasts)

    create_bt_table :broadcasts do |t|
      t.string :kind, null: false
      t.string :status, null: false, default: 'draft'
      t.datetime :scheduled_at
      t.datetime :sent_at
      t.integer :recipient_count
      t.jsonb :audience, null: false, default: {}
      t.bt_references :community, null: true
      t.bt_references :sender, null: false, target_table: :better_together_people
      t.bt_references :sent_by, null: true, target_table: :better_together_people
      t.bt_references :platform, null: false, index: { name: 'index_better_together_broadcasts_on_platform_id' }
    end

    add_index :better_together_broadcasts, %i[platform_id status scheduled_at],
              name: 'index_bt_broadcasts_on_platform_status_schedule'
    # Deleting whoever pressed send must not be blocked by, or take, someone else's broadcast.
    remove_foreign_key :better_together_broadcasts, column: :sent_by_id
    add_foreign_key :better_together_broadcasts, :better_together_people, column: :sent_by_id, on_delete: :nullify
  end

  def down
    drop_table :better_together_broadcasts if table_exists?(:better_together_broadcasts)
  end
end
