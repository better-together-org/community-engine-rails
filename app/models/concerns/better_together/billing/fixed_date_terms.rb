# frozen_string_literal: true

module BetterTogether
  module Billing
    # A price whose term ends on a calendar date instead of after a length (a season, or a yearly term that always ends on the
    # same day). The rule itself lives in TermEnd; this holds the columns' validations and the questions a price answers.
    #
    # A fixed-date price is stored as a yearly recurring price (its nominal schedule), so everything that compares schedules keeps
    # working. It is allowed only on a plan paid by methods Community Engine settles itself (no processor). A hosting tier cannot be
    # told apart yet: nothing in the code marks one (`hosted_access_level` is a free label on ordinary plans), so that exclusion waits
    # for the marker the hosting-tier work will add. All of it is one guard (`plan_can_take_a_date`): changing it changes no table.
    module FixedDateTerms
      extend ActiveSupport::Concern

      # Raised when an order is taken (again) for a season that has already ended.
      class TermEnded < StandardError; end

      TERM_END_KINDS = %w[length fixed_date].freeze
      SHORT_FIRST_TERMS = %w[prorated full next_term rollover_full rollover_prorated].freeze
      ROLLOVER_TERMS = %w[rollover_full rollover_prorated].freeze
      TERM_COLUMNS = %w[term_end_kind term_ends_on term_starts_on term_repeats short_first_term min_days_left].freeze

      included do
        validates :term_end_kind, inclusion: { in: TERM_END_KINDS }
        validates :short_first_term, inclusion: { in: SHORT_FIRST_TERMS }
        validates :min_days_left, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 366 }
        validate :fixed_date_rules, if: :fixed_date?
        validate :length_price_has_no_date, unless: :fixed_date?
        before_validation :take_yearly_schedule, if: :fixed_date?
      end

      def fixed_date? = term_end_kind == 'fixed_date'
      def one_time_season? = fixed_date? && !term_repeats?
      def repeating_fixed_date? = fixed_date? && term_repeats?

      # A repeating price whose steward lets a late buyer roll into the next full term (see TermEnd).
      def rollover_term? = ROLLOVER_TERMS.include?(short_first_term)

      # Whether a buyer paying at `now` is offered the roll-over: a repeating price with a roll-over setting and few enough days left.
      def rollover_offered?(now: Time.current) = fixed_date? && term_end.rollover_offered?(now:)

      def term_end(time_zone: term_time_zone) = TermEnd.new(self, time_zone:)

      # A one-time season is for sale until its date, with enough days left. Everything else is as for any price.
      def sale_closed?(now: Time.current) = fixed_date? && term_end.sale_closed?(now:)

      # A one-time season past its date: nothing is sold or confirmed for it.
      def term_ended?(now: Time.current) = one_time_season? && term_end.ended?(now:)

      # Taking a place for an ended season (an expired order paid late takes its place again) is refused.
      def reserve!(quantity: 1)
        raise TermEnded, 'that term has ended' if term_ended?

        super
      end

      # What the first term costs a buyer paying at `now`: the price, or a share of it for a date-based term joined part way through.
      def first_term_amount_cents(now: Time.current, rolled: true) = fixed_date? ? term_end.first_term_amount_cents(now:, rolled:) : amount_cents

      # Whether a subscriber on this price may move to the other from the next period: both repeat on the same month and day.
      def same_term_end_as?(other)
        return !other.fixed_date? unless fixed_date?
        return false unless other.fixed_date? && repeating_fixed_date? && other.repeating_fixed_date?

        [term_ends_on.month, term_ends_on.day] == [other.term_ends_on.month, other.term_ends_on.day]
      end

      private

      def term_time_zone = platform&.time_zone.presence || 'UTC'

      def take_yearly_schedule
        self.kind = 'recurring'
        self.interval = 'year'
        self.interval_count = 1
      end

      def fixed_date_rules # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        plan_can_take_a_date
        errors.add(:term_ends_on, :blank) && return if term_ends_on.blank?

        date_order_rules
        errors.add(:short_first_term, :next_term_needs_repeat) if (short_first_term == 'next_term' || rollover_term?) && !term_repeats?
        errors.add(:term_starts_on, :not_for_repeating) if term_repeats? && term_starts_on.present?
        errors.add(:term_starts_on, :needed_to_share_by_days) if one_time_season? && short_first_term == 'prorated' && term_starts_on.blank?
      end

      def date_order_rules # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity
        today = Time.current.in_time_zone(term_time_zone).to_date
        errors.add(:term_ends_on, :must_be_in_future) if new_record? && term_ends_on <= today
        errors.add(:term_ends_on, :within_a_year) if new_record? && term_repeats? && term_ends_on > today + 366
        errors.add(:term_starts_on, :before_end) if term_starts_on.present? && term_starts_on >= term_ends_on
      end

      def plan_can_take_a_date
        plan = product
        return if plan.is_a?(Plan) && plan.processor.blank?

        errors.add(:base, :date_term_needs_local_plan)
      end

      def length_price_has_no_date
        return if term_ends_on.blank? && term_starts_on.blank? && !term_repeats?

        errors.add(:base, :date_fields_need_date_term)
      end
    end
  end
end
