# frozen_string_literal: true

# One entry in a support request thread. Internal notes are never shown to the requester.
class CreateBetterTogetherSupportMessages < ActiveRecord::Migration[7.2]
  TABLE = :better_together_support_messages

  def up
    create_table_once
    add_reference_once(:platform, :better_together_platforms, :cascade)
    add_reference_once(:support_request, :better_together_support_requests, :cascade)
    add_reference_once(:author, :better_together_people, :nullify)
  end

  def down
    drop_table TABLE if table_exists?(TABLE)
  end

  private

  def create_table_once
    return if table_exists?(TABLE)

    create_bt_table :support_messages do |t|
      t.uuid :platform_id, null: false
      t.uuid :support_request_id, null: false
      t.uuid :author_id
      t.text :body, null: false
      t.string :kind, null: false
      t.string :source, null: false
    end
  end

  def add_reference_once(name, to_table, on_delete)
    column = :"#{name}_id"
    add_index TABLE, column unless index_exists?(TABLE, column)
    add_foreign_key TABLE, to_table, column:, on_delete: on_delete unless foreign_key_exists?(TABLE, column:)
  end
end
