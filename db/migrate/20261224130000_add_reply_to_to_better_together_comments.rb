# frozen_string_literal: true

# A reply can point at the reply it answers. If that one goes, the pointer is cleared.
class AddReplyToToBetterTogetherComments < ActiveRecord::Migration[7.2]
  def up
    return if column_exists?(:better_together_comments, :reply_to_id)

    add_column :better_together_comments, :reply_to_id, :uuid
    add_index :better_together_comments, :reply_to_id, name: 'index_better_together_comments_on_reply_to_id'
    add_foreign_key :better_together_comments, :better_together_comments, column: :reply_to_id, on_delete: :nullify
  end

  def down
    remove_column :better_together_comments, :reply_to_id if column_exists?(:better_together_comments, :reply_to_id)
  end
end
