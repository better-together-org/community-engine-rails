# frozen_string_literal: true

# The lists people page through are ordered newest first within a buyer or a platform. Each gets an index that serves the
# filter and the order together, so a long history does not sort in memory. Guarded.
class AddListPageIndexesToBetterTogetherBilling < ActiveRecord::Migration[7.2]
  INDEXES = [
    [:better_together_billing_orders, %i[buyer_id created_at], 'idx_bt_billing_orders_buyer_created'],
    [:better_together_billing_orders, %i[platform_id created_at], 'idx_bt_billing_orders_platform_created'],
    [:better_together_billing_subscription_terms, %i[platform_id created_at], 'idx_bt_billing_sub_terms_platform_created']
  ].freeze

  def up
    INDEXES.each do |table, columns, name|
      next unless table_exists?(table) && !index_name_exists?(table, name)

      add_index table, columns, name:, order: { created_at: :desc }
    end
  end

  def down
    INDEXES.each do |table, _columns, name|
      next unless table_exists?(table) && index_name_exists?(table, name)

      remove_index table, name:
    end
  end
end
