# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      # One normalized alert. severity, urgency, certainty and category use Common
      # Alerting Protocol values; texts is {language => {'title', 'type_label',
      # 'area_name', 'description', 'instruction'}}; geometry is a GeoJSON hash.
      AlertData = Data.define(:external_key, :active, :category, :event_code, :severity, :urgency, :certainty,
                              :level_key, :texts, :default_language, :area_codes, :geometry, :official_url,
                              :issued_at, :effective_at, :ends_at, :expires_at) do
        def initialize(external_key:, texts:, active: true, category: 'Met', event_code: nil, severity: 'Unknown',
                       urgency: 'Unknown', certainty: 'Unknown', level_key: nil, default_language: 'en',
                       area_codes: [], geometry: nil, official_url: nil, issued_at: nil, effective_at: nil,
                       ends_at: nil, expires_at: nil)
          external_key = external_key.to_s
          super
        end
      end
    end
  end
end
