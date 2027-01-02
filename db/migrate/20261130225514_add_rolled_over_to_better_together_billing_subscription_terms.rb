# frozen_string_literal: true

# Whether the subscription's first period was rolled over into the next full term (see the line item's `rolled_over`). The first
# period end is worked out from it, so it is kept on the term. False for every existing row. Additive and guarded.
class AddRolledOverToBetterTogetherBillingSubscriptionTerms < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_subscription_terms

  def change
    return unless table_exists?(TABLE)

    add_column TABLE, :rolled_over, :boolean, null: false, default: false unless column_exists?(TABLE, :rolled_over)
  end
end
