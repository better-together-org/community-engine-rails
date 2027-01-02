# frozen_string_literal: true

# The price a steward chose as a product's primary one, per kind. Null of every price means no choice, and the oldest price in
# sale is used. At most one primary price per product and kind, enforced by a partial unique index. Guarded.
class AddPrimaryToBetterTogetherBillingPrices < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_prices
  INDEX = 'idx_bt_billing_prices_one_primary'

  def up
    return unless table_exists?(TABLE)

    add_column TABLE, :primary, :boolean, null: false, default: false unless column_exists?(TABLE, :primary)
    return if index_name_exists?(TABLE, INDEX)

    add_index TABLE, %i[product_id kind], unique: true, where: '"primary"', name: INDEX
  end

  def down
    return unless table_exists?(TABLE)

    remove_index TABLE, name: INDEX if index_name_exists?(TABLE, INDEX)
    remove_column TABLE, :primary if column_exists?(TABLE, :primary)
  end
end
