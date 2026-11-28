# frozen_string_literal: true

require 'rails_helper'

# The lists people page through are newest first within a buyer or a platform; each has an index for filter and order together.
RSpec.describe 'Billing list page indexes' do # rubocop:disable RSpec/DescribeClass
  {
    better_together_billing_orders: %w[idx_bt_billing_orders_buyer_created idx_bt_billing_orders_platform_created],
    better_together_billing_subscription_terms: %w[idx_bt_billing_sub_terms_platform_created]
  }.each do |table, names|
    it "indexes #{table} by owner and creation date" do
      expect(ActiveRecord::Base.connection.indexes(table).map(&:name)).to include(*names)
    end
  end
end
