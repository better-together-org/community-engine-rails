# frozen_string_literal: true

class CreateBetterTogetherBroadcasts < ActiveRecord::Migration[7.2]
  # Each part is guarded on its own, so a partly built table is completed.
  def up
    create_broadcasts
    add_broadcast_indexes
    add_broadcast_foreign_keys
  end

  def down
    drop_table :better_together_broadcasts if table_exists?(:better_together_broadcasts)
  end

  private

  def create_broadcasts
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
  end

  def add_broadcast_indexes
    %i[community_id sender_id sent_by_id].each do |column|
      add_index :better_together_broadcasts, column, if_not_exists: true
    end
    add_index :better_together_broadcasts, :platform_id, name: 'index_better_together_broadcasts_on_platform_id',
                                                         if_not_exists: true
    add_index :better_together_broadcasts, %i[platform_id status scheduled_at],
              name: 'index_bt_broadcasts_on_platform_status_schedule', if_not_exists: true
  end

  def add_broadcast_foreign_keys
    ensure_foreign_key :community_id, :better_together_communities
    ensure_foreign_key :sender_id, :better_together_people
    ensure_foreign_key :platform_id, :better_together_platforms
    # Deleting whoever pressed send must not be blocked by, or take, someone else's broadcast.
    ensure_foreign_key :sent_by_id, :better_together_people, on_delete: :nullify
  end

  def ensure_foreign_key(column, target, on_delete: nil)
    existing = foreign_keys(:better_together_broadcasts).find { |key| key.column == column.to_s }
    return if existing && existing.on_delete == on_delete

    remove_foreign_key :better_together_broadcasts, column: column if existing
    add_foreign_key :better_together_broadcasts, target, column: column, on_delete: on_delete
  end
end
