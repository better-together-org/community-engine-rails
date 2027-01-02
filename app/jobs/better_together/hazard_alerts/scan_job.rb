# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Enqueues one refresh per enabled source.
    class ScanJob < BaseJob
      def perform
        Source.enabled.pluck(:id).each { |id| RefreshSourceJob.perform_later(id) }
      end
    end
  end
end
