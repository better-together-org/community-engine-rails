# frozen_string_literal: true

# A request for help, from the platform it came from to the platform whose staff answer it.
class CreateBetterTogetherSupportRequests < ActiveRecord::Migration[7.2]
  TABLE = :better_together_support_requests

  def up
    create_table_once
    add_index TABLE, %i[recipient_platform_id status] unless index_exists?(TABLE, %i[recipient_platform_id status])
    add_index TABLE, :guest_email unless index_exists?(TABLE, :guest_email)
    add_reference_once(:platform, :better_together_platforms, :cascade)
    # No cascade: removing an operator must not silently delete what hosted platforms asked it.
    add_reference_once(:recipient_platform, :better_together_platforms, nil)
    add_reference_once(:requester, :better_together_people, :nullify)
    add_reference_once(:assignee, :better_together_people, :nullify)
    add_reference_once(:parent, TABLE, :nullify)
  end

  def down
    drop_table TABLE if table_exists?(TABLE)
  end

  private

  def create_table_once
    return if table_exists?(TABLE)

    create_bt_table :support_requests do |t|
      t.uuid :platform_id, null: false
      t.uuid :recipient_platform_id, null: false
      t.uuid :requester_id
      t.uuid :assignee_id
      t.uuid :parent_id
      t.text :guest_name
      t.string :guest_email
      t.string :category, null: false
      t.text :subject, null: false
      t.string :status, null: false
      t.string :source, null: false
      t.datetime :confirmed_at
      t.datetime :resolved_at
      t.datetime :closed_at
    end
  end

  def add_reference_once(name, to_table, on_delete)
    column = :"#{name}_id"
    add_index TABLE, column unless index_exists?(TABLE, column)
    add_foreign_key TABLE, to_table, column:, on_delete: on_delete unless foreign_key_exists?(TABLE, column:)
  end
end
