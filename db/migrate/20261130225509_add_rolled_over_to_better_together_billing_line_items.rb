# frozen_string_literal: true

# Whether the buyer took the roll-over on this line: a repeating date-based term bought late in the term runs through the next
# full term instead of ending with the current one. False for every existing row. Additive and guarded.
class AddRolledOverToBetterTogetherBillingLineItems < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_line_items

  def change
    return unless table_exists?(TABLE)

    add_column TABLE, :rolled_over, :boolean, null: false, default: false unless column_exists?(TABLE, :rolled_over)
  end
end
