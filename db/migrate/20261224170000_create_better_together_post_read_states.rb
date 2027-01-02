# frozen_string_literal: true

# When each person last read a discussion, so new replies can be pointed out to them alone.
class CreateBetterTogetherPostReadStates < ActiveRecord::Migration[7.2]
  TABLE = :better_together_post_read_states
  UNIQUE = 'index_bt_post_read_states_on_person_post_platform'

  def up
    create_table_once
    add_index TABLE, %i[person_id post_id platform_id], unique: true, name: UNIQUE unless index_name_exists?(TABLE, UNIQUE)
    add_reference_once(:person, :better_together_people)
    add_reference_once(:post, :better_together_posts)
    add_reference_once(:platform, :better_together_platforms)
  end

  def down
    drop_table TABLE if table_exists?(TABLE)
  end

  private

  def create_table_once
    return if table_exists?(TABLE)

    create_bt_table :post_read_states do |t|
      t.uuid :person_id, null: false
      t.uuid :post_id, null: false
      t.uuid :platform_id, null: false
      t.datetime :last_read_at, null: false
    end
  end

  def add_reference_once(name, to_table)
    column = :"#{name}_id"
    add_index TABLE, column unless index_exists?(TABLE, column)
    add_foreign_key TABLE, to_table, column:, on_delete: :cascade unless foreign_key_exists?(TABLE, column:)
  end
end
