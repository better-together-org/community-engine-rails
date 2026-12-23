# frozen_string_literal: true

module BetterTogether
  module Geography
    # The municipal standing a settlement held over a date range. Open ends mean "not recorded", not "unbounded".
    # The vocabulary comes from BetterTogether.settlement_municipal_statuses, which hosts extend.
    class SettlementStatus < ApplicationRecord
      belongs_to :settlement, class_name: 'BetterTogether::Geography::Settlement', inverse_of: :statuses

      validates :municipal_status, inclusion: { in: ->(_) { BetterTogether.settlement_municipal_statuses } }
      validates :authority, presence: true
      validate :valid_to_after_valid_from

      # Statuses may overlap, so ties on the start date go to the most recently recorded.
      scope :latest_first, lambda {
        order(arel_table[:valid_from].desc.nulls_last, arel_table[:created_at].desc, arel_table[:id].asc)
      }
      scope :on, lambda { |date|
        where(valid_from: nil).or(where(valid_from: ..date))
                              .merge(where(valid_to: nil).or(where(valid_to: date..)))
      }
      scope :current, -> { on(Time.zone.today) }

      def in_force_on?(date)
        (valid_from.nil? || valid_from <= date) && (valid_to.nil? || valid_to >= date)
      end

      # The same order as `latest_first`, for preloaded rows.
      def recency_key
        start = valid_from ? [0, -valid_from.jd] : [1, 0]
        [*start, -created_at.to_r, id.to_s]
      end

      def incorporated?
        BetterTogether.settlement_incorporated_statuses.include?(municipal_status)
      end

      private

      def valid_to_after_valid_from
        return if valid_to.blank? || valid_from.blank? || valid_to >= valid_from

        errors.add(:valid_to, :invalid)
      end
    end
  end
end
