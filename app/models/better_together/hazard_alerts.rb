# frozen_string_literal: true

module BetterTogether
  # Official hazard warnings. The core knows no service or country: each source
  # names a provider adapter (see HazardAlerts::Registry) that returns normalized
  # alerts in Common Alerting Protocol terms with its own level scheme.
  module HazardAlerts
    # A source not reached successfully for this long can no longer vouch for "no alerts".
    STALE_AFTER = 20.minutes

    def self.table_name_prefix
      'better_together_hazard_alerts_'
    end

    # Switched on and at least one enabled source exists.
    def self.enabled?
      feature_enabled? && Source.enabled.exists?
    end

    # BETTER_TOGETHER_HAZARD_ALERTS_ENABLED=false is a hard kill switch; otherwise the
    # host platform's hazard_alerts_enabled setting decides (default on).
    def self.feature_enabled?
      return false unless BetterTogether.hazard_alerts_enabled

      host = Platform.find_by(host: true)
      host.nil? || host.hazard_alerts_enabled != false
    end
  end
end
