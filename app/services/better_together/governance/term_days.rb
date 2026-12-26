# frozen_string_literal: true

module BetterTogether
  module Governance
    # Turns the calendar days entered for a term into times. Noon UTC reads as the same day nearly everywhere,
    # today never lands in the future, and a term may start and end on one day.
    class TermDays
      attr_reader :starts_at, :ends_at

      # Raises Date::Error for text that is not a date.
      def initialize(starts_on: nil, ends_on: nil, starts_at: nil)
        @starts_at = instant(starts_on) || starts_at
        @ends_at = after_start(instant(ends_on))
      end

      private

      def instant(value)
        return if value.blank?

        day = Date.iso8601(value)
        noon = Time.utc(day.year, day.month, day.day, 12)
        day == Time.current.utc.to_date ? [noon, Time.current].min : noon
      end

      def after_start(time)
        return time unless time && starts_at && time <= starts_at && time.utc.to_date == starts_at.utc.to_date

        starts_at + 1.second
      end
    end
  end
end
