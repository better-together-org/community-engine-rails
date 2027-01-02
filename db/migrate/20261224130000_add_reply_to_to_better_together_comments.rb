# frozen_string_literal: true

# A reply can point at the reply it answers. If that one goes, the pointer is cleared.
class AddReplyToToBetterTogetherComments < ActiveRecord::Migration[7.2]
  def up
    table = :better_together_comments
    add_column table, :reply_to_id, :uuid unless column_exists?(table, :reply_to_id)
    unless index_exists?(table, :reply_to_id)
      add_index table, :reply_to_id, name: 'index_better_together_comments_on_reply_to_id'
    end
    return if foreign_key_exists?(table, column: :reply_to_id)

    add_foreign_key table, table, column: :reply_to_id, on_delete: :nullify
  end

  def down
    remove_column :better_together_comments, :reply_to_id if column_exists?(:better_together_comments, :reply_to_id)
  end
end
