# frozen_string_literal: true

# The language a person without an account used, so their emails match it.
class AddGuestLocaleToBetterTogetherSupportRequests < ActiveRecord::Migration[7.2]
  def change
    return if column_exists?(:better_together_support_requests, :guest_locale)

    add_column :better_together_support_requests, :guest_locale, :string
  end
end
