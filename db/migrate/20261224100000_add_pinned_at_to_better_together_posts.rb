# frozen_string_literal: true

class AddPinnedAtToBetterTogetherPosts < ActiveRecord::Migration[7.2]
  def change
    add_column :better_together_posts, :pinned_at, :datetime, if_not_exists: true
    add_index :better_together_posts, %i[platform_id pinned_at],
              name: 'index_bt_posts_on_platform_and_pinned_at', if_not_exists: true
  end
end
