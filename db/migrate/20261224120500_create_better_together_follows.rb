# frozen_string_literal: true

class CreateBetterTogetherFollows < ActiveRecord::Migration[7.2]
  def up
    create_follows
    add_notified_marker
  end

  def down
    remove_column :better_together_posts, :followers_notified_at if column_exists?(:better_together_posts, :followers_notified_at)
    drop_table :better_together_follows if table_exists?(:better_together_follows)
  end

  private

  def create_follows
    return if table_exists?(:better_together_follows)

    create_bt_table :follows do |t|
      t.string :state, null: false, default: 'following'
      t.string :followable_type, null: false
      t.uuid :followable_id, null: false
      t.bt_references :person, null: false
      t.bt_references :community, null: true
      t.bt_references :platform, null: false, index: { name: 'index_better_together_follows_on_platform_id' }
    end

    add_follow_indexes
    # A category follow goes with its community.
    remove_foreign_key :better_together_follows, column: :community_id
    add_foreign_key :better_together_follows, :better_together_communities, column: :community_id, on_delete: :cascade
  end

  # One row per person and target; category follows are per community.
  def add_follow_indexes
    columns = %i[platform_id person_id followable_type followable_id]
    add_index :better_together_follows, columns, unique: true, where: 'community_id IS NULL',
                                                 name: 'index_bt_follows_unique_target'
    add_index :better_together_follows, columns + %i[community_id], unique: true, where: 'community_id IS NOT NULL',
                                                                    name: 'index_bt_follows_unique_in_community'
    add_index :better_together_follows, %i[followable_type followable_id state], name: 'index_bt_follows_on_target'
  end

  # Set once followers have been told about a post. Posts already published count as told.
  def add_notified_marker
    return if column_exists?(:better_together_posts, :followers_notified_at)

    add_column :better_together_posts, :followers_notified_at, :datetime
    execute <<~SQL.squish
      UPDATE better_together_posts SET followers_notified_at = published_at
      WHERE published_at IS NOT NULL AND published_at <= CURRENT_TIMESTAMP
    SQL
  end
end
