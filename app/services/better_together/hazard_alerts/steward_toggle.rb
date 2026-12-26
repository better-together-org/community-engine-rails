# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    # Switches hazard alerts or one source on or off for a host steward and records
    # who changed what, the same way the weather switches do.
    class StewardToggle < BetterTogether::Weather::StewardToggle
      KEYS = {
        'BetterTogether::Platform' => 'hazard_alerts.feature.toggled',
        'BetterTogether::HazardAlerts::Source' => 'hazard_alerts.source.toggled'
      }.freeze

      private

      def platform_attribute
        :hazard_alerts_enabled
      end

      def label
        platform? ? @record.name : @record.identifier
      end
    end
  end
end
