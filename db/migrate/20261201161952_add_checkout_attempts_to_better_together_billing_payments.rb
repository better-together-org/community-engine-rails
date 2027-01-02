# frozen_string_literal: true

# How many checkout sessions have been started for a payment. A retried or double-submitted pay request names the attempt it
# was shown, so the server can tell it from a genuine "pay again" and hand back the same session instead of making another. Guarded.
class AddCheckoutAttemptsToBetterTogetherBillingPayments < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_payments

  def up
    return unless table_exists?(TABLE)

    add_column TABLE, :checkout_attempts, :integer, null: false, default: 0 unless column_exists?(TABLE, :checkout_attempts)
  end

  def down
    return unless table_exists?(TABLE)

    remove_column TABLE, :checkout_attempts if column_exists?(TABLE, :checkout_attempts)
  end
end
