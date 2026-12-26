# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Every current alert from the enabled sources, for the alerts page. Answers the
    # same questions as SettlementAlerts, across the whole region the sources read.
    class RegionAlerts
      def initialize(alerts, sources: Source.enabled.order(:identifier), now: Time.current)
        @scope = alerts
        @sources = sources
        @now = now
      end

      def sources
        @sources.to_a
      end

      # Most serious level first, then by type.
      def alerts
        @alerts ||= @scope.without_area.includes(:source)
                          .to_a.sort_by { |alert| [-alert.level.rank, alert.text(:type_label).to_s] }
      end

      def reliable?
        sources.any? && sources.all? { |source| source.fresh?(now: @now) }
      end

      def status
        return :out_of_date unless reliable?

        alerts.any? ? :alerts : :clear
      end

      def checked_at
        times = sources.map(&:last_success_at)
        times.min unless times.any?(&:nil?)
      end
    end
  end
end
