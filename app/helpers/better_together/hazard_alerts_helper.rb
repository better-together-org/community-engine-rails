# frozen_string_literal: true

module BetterTogether
  # What the alert pages show. Levels, labels and colours come from each source's
  # provider, so nothing here knows a service or a colour.
  module HazardAlertsHelper
    # Stored alerts for a settlement, or nil when no enabled source covers it.
    def hazard_alerts_for(settlement)
      return unless BetterTogether::HazardAlerts.feature_enabled?

      summary = BetterTogether::HazardAlerts::SettlementAlerts.new(settlement)
      summary if summary.covered?
    end

    # The lang attribute for alert text the source does not publish in the reader's language.
    def hazard_alert_lang(alert)
      language = alert.text_language
      language unless language == I18n.locale.to_s
    end

    # The alerts that have an area to draw, found without loading the polygons.
    def hazard_alert_mapped(alerts)
      ids = BetterTogether::HazardAlerts::Alert.where(id: alerts.map(&:id)).where.not(area: nil).ids.to_set
      alerts.select { |alert| ids.include?(alert.id) }
    end

    def hazard_alert_map_center(settlement)
      point = settlement.space&.to_rgeo_point
      "#{point.y},#{point.x}" if point
    end

    def hazard_alert_time(time)
      I18n.l(time.in_time_zone, format: :long) if time
    end

    # One per distinct set of credits, so two sources of one service are credited once.
    def hazard_alert_providers(sources)
      sources.filter_map { |source| hazard_alert_provider(source) }
             .uniq { |provider| [provider.official_url(I18n.locale), provider.attribution, provider.licence_url] }
    end

    # nil when the source's provider is no longer installed.
    def hazard_alert_provider(source)
      source.provider
    rescue BetterTogether::HazardAlerts::Registry::UnknownProvider
      nil
    end
  end
end
