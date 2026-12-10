# frozen_string_literal: true

module BetterTogether
  module Billing
    # Where each billing period of a plan starts and ends.
    #
    # Every period is counted from one **anchor** (the moment the subscription began), never from the
    # period before it, so a subscription that began on January 31 renews on February 28 (or 29), then
    # March 31, not the 28th from then on: Rails clamps a day that does not exist, and the next period is
    # worked out from the anchor again. The sums are done in the platform's time zone, so a renewal at
    # 9 a.m. stays at 9 a.m. across a daylight saving change; the times are stored in UTC.
    #
    #   Periods.starts_at(anchor:, plan:, sequence: 3, time_zone: platform.time_zone)
    module Periods
      module_function

      # Whole months in one period of the plan.
      def months(price) = price.interval_count * (price.billing_interval == 'year' ? 12 : 1)

      # When period `sequence` begins. `anchor_sequence` is the period the anchor itself begins (0 unless
      # a subscription was started again after lapsing; see Subscriptions::OrderPaid).
      def starts_at(anchor:, price:, sequence:, time_zone: 'UTC', anchor_sequence: 0, rolled_over: true) # rubocop:disable Metrics/ParameterLists
        raise ArgumentError, 'a price that does not renew has no periods' unless price.recurring?
        return fixed_starts_at(anchor:, price:, sequence:, time_zone:, anchor_sequence:, rolled_over:) if price.fixed_date?

        anchor.in_time_zone(time_zone).advance(months: months(price) * (sequence - anchor_sequence)).utc
      end

      # When period `sequence` ends, which is when the next begins.
      def ends_at(anchor:, price:, sequence:, time_zone: 'UTC', anchor_sequence: 0, rolled_over: true) # rubocop:disable Metrics/ParameterLists
        return fixed_ends_at(anchor:, price:, sequence:, time_zone:, anchor_sequence:, rolled_over:) if price.fixed_date?

        starts_at(anchor:, price:, sequence: sequence + 1, time_zone:, anchor_sequence:)
      end

      # A fixed-date term's first period begins at the anchor; each later one begins where the one before ended.
      def fixed_starts_at(anchor:, price:, sequence:, time_zone:, anchor_sequence:, rolled_over:) # rubocop:disable Metrics/ParameterLists
        raise ArgumentError, 'no period before the anchor' if sequence < anchor_sequence

        if sequence == anchor_sequence
          anchor.utc
        else
          fixed_ends_at(anchor:, price:, sequence: sequence - 1, time_zone:, anchor_sequence:,
                        rolled_over:)
        end
      end

      # The nth end after the anchor on the price's date, in the platform's time zone (see TermEnd).
      def fixed_ends_at(anchor:, price:, sequence:, time_zone:, anchor_sequence:, rolled_over:) # rubocop:disable Metrics/ParameterLists
        raise ArgumentError, 'no period before the anchor' if sequence < anchor_sequence

        TermEnd.new(price, time_zone:).end_at(anchor:, index: sequence - anchor_sequence, rolled: rolled_over)
      end
    end
  end
end
