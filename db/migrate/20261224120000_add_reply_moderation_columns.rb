# frozen_string_literal: true

# Editing, removal, hiding and locking of replies, and the earlier text kept on a safety case.
class AddReplyModerationColumns < ActiveRecord::Migration[7.2]
  def change
    %i[edited_at hidden_at removed_at].each do |column|
      add_column :better_together_comments, column, :datetime, if_not_exists: true
    end
    add_column :better_together_comments, :hidden_by_id, :uuid, if_not_exists: true
    add_index :better_together_comments, :hidden_by_id, if_not_exists: true
    add_foreign_key :better_together_comments, :better_together_people, column: :hidden_by_id,
                                                                        on_delete: :nullify, if_not_exists: true
    add_column :better_together_posts, :locked_at, :datetime, if_not_exists: true
    add_column :better_together_safety_cases, :evidence, :jsonb, default: [], null: false, if_not_exists: true
  end
end
