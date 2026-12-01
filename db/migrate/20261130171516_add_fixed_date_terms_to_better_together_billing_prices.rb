# frozen_string_literal: true

# How long a price's term runs: after a length (today's behaviour, the default) or until a calendar date. A fixed-date price ends on
# `term_ends_on` and either runs once (a season) or repeats on the same month and day every year. Existing rows read as length-based.
# Additive and guarded, so it is safe against a partly applied schema.
class AddFixedDateTermsToBetterTogetherBillingPrices < ActiveRecord::Migration[7.2]
  TABLE = :better_together_billing_prices
  CHECK = 'chk_bt_billing_prices_term_end'
  CHECK_SQL = "(term_end_kind = 'length' AND term_ends_on IS NULL AND term_starts_on IS NULL AND term_repeats = FALSE) OR " \
              "(term_end_kind = 'fixed_date' AND term_ends_on IS NOT NULL)"
  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def up
    return unless table_exists?(TABLE)

    unless column_exists?(TABLE, :term_end_kind)
      add_column TABLE, :term_end_kind, :string, null: false, default: 'length'
    end

    unless column_exists?(TABLE, :term_ends_on)
      add_column TABLE, :term_ends_on, :date
    end

    unless column_exists?(TABLE, :term_starts_on)
      add_column TABLE, :term_starts_on, :date
    end

    unless column_exists?(TABLE, :term_repeats)
      add_column TABLE, :term_repeats, :boolean, null: false, default: false
    end

    unless column_exists?(TABLE, :short_first_term)
      add_column TABLE, :short_first_term, :string, null: false, default: 'prorated'
    end

    unless column_exists?(TABLE, :min_days_left)
      add_column TABLE, :min_days_left, :integer, null: false, default: 1
    end

    return if check_constraint_exists?(TABLE, name: CHECK)

    add_check_constraint TABLE, CHECK_SQL, name: CHECK
  end

  def down
    return unless table_exists?(TABLE)

    remove_check_constraint TABLE, name: CHECK if check_constraint_exists?(TABLE, name: CHECK)
    remove_column TABLE, :term_end_kind if column_exists?(TABLE, :term_end_kind)

    remove_column TABLE, :term_ends_on if column_exists?(TABLE, :term_ends_on)

    remove_column TABLE, :term_starts_on if column_exists?(TABLE, :term_starts_on)

    remove_column TABLE, :term_repeats if column_exists?(TABLE, :term_repeats)

    remove_column TABLE, :short_first_term if column_exists?(TABLE, :short_first_term)

    remove_column TABLE, :min_days_left if column_exists?(TABLE, :min_days_left)
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
end
