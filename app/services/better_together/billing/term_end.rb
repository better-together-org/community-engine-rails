# frozen_string_literal: true

module BetterTogether
  module Billing
    # Where a fixed-date term ends, read from a price that says "ends on a calendar date" instead of "after a length".
    #
    # A date means the end of that calendar day in the platform's time zone, so the stored end is the start of the next day
    # there, converted to UTC. A February 29 date ends on February 28 in years without one. A price either runs once (a
    # season: one end, no renewal) or repeats every year on the same month and day; the nth end after a purchase is always worked
    # out from the purchase and the rule, never from the end before it, so nothing drifts.
    #
    # It also answers what the first term costs a buyer who joins part way through: a share of the price by calendar days left
    # (counting today and the end date), the full price when the steward chose that, and never less than a day's share or more
    # than the price. A repeating price with `next_term` starts a buyer who joins with fewer than `min_days_left` days left on
    # the term after the current one, at the full price.
    #
    #   TermEnd.new(price, time_zone: platform.time_zone).first_term_amount_cents(now: Time.current)
    class TermEnd
      def initialize(price, time_zone: 'UTC')
        @price = price
        @zone = ActiveSupport::TimeZone[time_zone.to_s] || ActiveSupport::TimeZone['UTC']
      end

      def repeats? = price.term_repeats?

      # The end of the date, as a UTC time: the start of the day after it in the platform's zone.
      def end_instant(date) = zone.local(date.year, date.month, date.day).advance(days: 1).utc

      # The date a term ending in `year` ends on. A day the month does not have (February 29) falls back to the month's last day.
      def occurrence(year)
        month = price.term_ends_on.month
        Date.new(year, month, [price.term_ends_on.day, Date.new(year, month, -1).day].min)
      end

      # The date of the first end after `at`. `rolled` is whether a buyer offered the roll-over took it.
      def first_end_date(at, rolled: true)
        today = local_date(at)
        return price.term_ends_on unless repeats?

        year = today.year
        year += 1 while end_instant(occurrence(year)) <= at
        short_start?(today, occurrence(year), rolled) ? occurrence(year + 1) : occurrence(year)
      end

      # The nth end after `anchor` (0 is the first), as a UTC time.
      def end_at(anchor:, index: 0, rolled: true)
        first = first_end_date(anchor, rolled:)
        return end_instant(first) if index.zero?
        raise ArgumentError, 'a one-time season has one period' unless repeats?

        end_instant(occurrence(first.year + index))
      end

      # A one-time season is closed to new buyers after its date and with fewer than `min_days_left` days left. A repeating price
      # is always for sale.
      def sale_closed?(now: Time.current)
        return false if repeats?

        now >= end_instant(price.term_ends_on) || days_left(local_date(now), price.term_ends_on) < price.min_days_left
      end

      # A one-time season whose date has passed. Unlike `sale_closed?` it does not close early for too few days left: a buyer who
      # ordered in time may still be confirmed while any of the term remains.
      def ended?(now: Time.current) = !repeats? && now >= end_instant(price.term_ends_on)

      # Whether a buyer paying at `now` may roll into the next full term: a repeating price with a roll-over setting, and the days left
      # in the current term at or under the steward's window (`min_days_left`).
      def rollover_offered?(now: Time.current)
        repeats? && price.rollover_term? && days_left(local_date(now), occurrence_after(local_date(now), now)) <= price.min_days_left
      end

      # What the first term costs a buyer paying at `now`, in cents. A buyer who rolled over pays the full price once, or the share of
      # the current term plus the full price, as the steward chose.
      def first_term_amount_cents(now: Time.current, rolled: true)
        full = price.amount_cents.to_i
        today = local_date(now)
        ends = occurrence_after(today, now)
        return full if full.zero? || price.short_first_term == 'full'
        return rolled_amount(full, today, ends) if short_start?(today, ends, rolled)

        shared_amount(full, today, ends)
      end

      private

      attr_reader :price, :zone

      def local_date(at) = at.in_time_zone(zone).to_date

      def days_left(today, ends_on) = (ends_on - today).to_i + 1

      # A buyer joining a repeating term starts on the term after the current one when the steward chose `next_term` and too few days are
      # left, or chose a roll-over, few enough days are left and the buyer took it.
      def short_start?(today, ends_on, rolled)
        return false unless repeats?
        return days_left(today, ends_on) < price.min_days_left if price.short_first_term == 'next_term'

        price.rollover_term? && rolled && days_left(today, ends_on) <= price.min_days_left
      end

      def rolled_amount(full, today, ends_on)
        price.short_first_term == 'rollover_prorated' ? shared_amount(full, today, ends_on) + full : full
      end

      # The current term's end date for a repeating price, before any move to the next term.
      def occurrence_after(today, now)
        return price.term_ends_on unless repeats?

        year = today.year
        year += 1 while end_instant(occurrence(year)) <= now
        occurrence(year)
      end

      # The day a term begins: the day after the previous end for a repeating price, else the steward's start date.
      def term_start_for(ends_on) = repeats? ? occurrence(ends_on.year - 1) + 1 : price.term_starts_on

      # The share of `full` for the days from `today` (or the term's start, if later) to `ends_on`, between a day's share and the full price.
      def shared_amount(full, today, ends_on)
        started = term_start_for(ends_on)
        total = (ends_on - started).to_i + 1
        left = (ends_on - [today, started].max).to_i + 1
        share(full, left, total).clamp(share(full, 1, total), full)
      end

      # Rounded half up, to the cent.
      def share(full, left, total) = (Rational(full * left, total) + Rational(1, 2)).floor
    end
  end
end
