# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # What a host steward sees: the switch, and each source's last check, last error
    # and covered settlements.
    class StewardOverview
      attr_reader :now

      def initialize(now: Time.current)
        @now = now
      end

      def env_forced_off?
        !BetterTogether.hazard_alerts_enabled
      end

      def setting_enabled?
        Current.host_platform.nil? || Current.host_platform.hazard_alerts_enabled != false
      end

      def sources
        @sources ||= Source.includes(coverages: { settlement: %i[string_translations space] }).order(:identifier).to_a
      end

      def settlement_names(source)
        names(source.coverages)
      end

      # Settlements whose pages cannot confirm "no alerts" although the source may be healthy.
      def unplaceable_names(source)
        names(source.coverages.reject { |coverage| placeable?(coverage) })
      end

      private

      # Whether there is a blind spot depends only on the source and on what the coverage
      # can match by, so it is asked once for each such combination.
      def placeable?(coverage)
        return false unless coverage.matchable?

        key = [coverage.source_id, coverage.area_codes.empty?, coverage.point.present?]
        @blind_spots ||= {}
        @blind_spots[key] = coverage.blind_spot?(now:) unless @blind_spots.key?(key)
        !@blind_spots[key]
      end

      def names(coverages)
        coverages.filter_map { |coverage| coverage.settlement&.name }.sort_by(&:downcase)
      end
    end
  end
end
