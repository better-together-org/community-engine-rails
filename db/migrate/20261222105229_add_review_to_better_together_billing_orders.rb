# frozen_string_literal: true

# An order whose processor charged something other than what Community Engine worked out keeps the charged amounts in its
# totals, and keeps what was worked out here, so a steward can review it. Guarded.
class AddReviewToBetterTogetherBillingOrders < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_orders
  COLUMNS = { review_reason: :string, calculated_total_cents: :bigint, calculated_tax_cents: :bigint }.freeze

  def up
    return unless table_exists?(TABLE)

    COLUMNS.each { |name, type| add_column TABLE, name, type unless column_exists?(TABLE, name) }
  end

  def down
    return unless table_exists?(TABLE)

    COLUMNS.each_key { |name| remove_column TABLE, name if column_exists?(TABLE, name) }
  end
end
