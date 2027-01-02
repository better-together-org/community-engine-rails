# frozen_string_literal: true

class CreateBetterTogetherFollows < ActiveRecord::Migration[7.2]
  def up
    # Each part is guarded on its own, so a partly built table is completed.
    create_follows
    add_follow_indexes
    add_follow_foreign_keys
    add_notified_marker
    queue_scheduled_notices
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
  end

  # One row per person and target; category follows are per community.
  def add_follow_indexes
    add_reference_indexes
    columns = %i[platform_id person_id followable_type followable_id]
    add_index :better_together_follows, columns, unique: true, where: 'community_id IS NULL',
                                                 name: 'index_bt_follows_unique_target', if_not_exists: true
    add_index :better_together_follows, columns + %i[community_id], unique: true, where: 'community_id IS NOT NULL',
                                                                    name: 'index_bt_follows_unique_in_community',
                                                                    if_not_exists: true
    add_index :better_together_follows, %i[followable_type followable_id state], name: 'index_bt_follows_on_target',
                                                                                 if_not_exists: true
  end

  def add_reference_indexes
    add_index :better_together_follows, :person_id, if_not_exists: true
    add_index :better_together_follows, :community_id, if_not_exists: true
    add_index :better_together_follows, :platform_id, name: 'index_better_together_follows_on_platform_id',
                                                      if_not_exists: true
  end

  def add_follow_foreign_keys
    ensure_foreign_key :person_id, :better_together_people
    ensure_foreign_key :platform_id, :better_together_platforms
    # A category follow goes with its community.
    ensure_foreign_key :community_id, :better_together_communities, on_delete: :cascade
  end

  def ensure_foreign_key(column, target, on_delete: nil)
    existing = foreign_keys(:better_together_follows).find { |key| key.column == column.to_s }
    return if existing && existing.on_delete == on_delete

    remove_foreign_key :better_together_follows, column: column if existing
    add_foreign_key :better_together_follows, target, column: column, on_delete: on_delete
  end

  # Posts scheduled before the upgrade have no job waiting. The job claims the post before it tells
  # anyone, so queueing one twice sends nothing twice.
  def queue_scheduled_notices
    BetterTogether::Post.reset_column_information
    BetterTogether::Post.where(followers_notified_at: nil, published_at: Time.current..).find_each do |post|
      BetterTogether::FollowNoticeJob.set(wait_until: post.published_at).perform_later(post)
    end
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
