# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Refreshes the alerts of one source.
    class RefreshSourceJob < BaseJob
      def perform(source_id)
        source = Source.enabled.find_by(id: source_id)
        RefreshSource.call(source) if source
      end
    end
  end
end
