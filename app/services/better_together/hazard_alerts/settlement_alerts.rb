# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # What one settlement's pages show, from stored rows only: the current alerts and
    # whether their absence can be trusted.
    class SettlementAlerts
      def initialize(settlement, now: Time.current)
        @settlement = settlement
        @now = now
      end

      def covered?
        coverages.any?
      end

      # Most serious level first, then by type.
      def alerts
        @alerts ||= coverages.flat_map { |coverage| coverage.current_alerts(now: @now).without_area.to_a }
                             .uniq.sort_by { |alert| [-alert.level.rank, alert.text(:type_label).to_s] }
      end

      # False when a source is stale or cannot be matched: the page must not say "no alerts".
      def reliable?
        covered? && !stale? && coverages.all? { |coverage| coverage.placeable?(now: @now) }
      end

      # A source has not been reached recently.
      def stale?
        coverages.any? { |coverage| !coverage.source.fresh?(now: @now) }
      end

      def status
        return :not_covered unless covered?
        return :out_of_date if stale?
        return :unconfirmed unless reliable?

        alerts.any? ? :alerts : :clear
      end

      # The oldest of the sources' last successful checks.
      def checked_at
        times = coverages.map { |coverage| coverage.source.last_success_at }
        times.min unless times.any?(&:nil?)
      end

      def coverages
        @coverages ||= if HazardAlerts.feature_enabled?
                         Coverage.where(settlement: @settlement, source_id: Source.enabled.select(:id))
                                 .includes(:source, settlement: :space).to_a
                       else
                         []
                       end
      end
    end
  end
end
