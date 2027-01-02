# frozen_string_literal: true

# Who wrote a message without an account cannot be told from an empty author: deleting a staff
# account empties it too.
class AddFromGuestToBetterTogetherSupportMessages < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_support_messages, :from_guest)

    add_column :better_together_support_messages, :from_guest, :boolean, null: false, default: false
  end
end
