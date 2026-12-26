# frozen_string_literal: true

module BetterTogether
  module HazardAlerts
    module Providers
      class EnvironmentCanada
        # Turns weather-alerts features into AlertData. The feed gives one feature per
        # forecast zone and alert code, which is the alert's identity.
        class Parser
          SEVERITY = { 'Moderate' => 'Moderate', 'High' => 'Severe', 'Extreme' => 'Extreme' }.freeze

          # @return [Array(Array<AlertData>, Integer)] alerts and how many features had no identity
          def self.parse(features)
            readable = features.select { |feature| identity(feature) }
            alerts = readable.group_by { |feature| identity(feature) }
                             .map { |key, group| new(key, newest(group)).alert }
            [alerts, features.size - readable.size]
          end

          def self.identity(feature)
            zone, code = (feature['properties'] || {}).values_at('feature_id', 'alert_code')
            "#{zone}:#{code}" if zone.present? && code.present?
          end

          # An active entry outranks an ended one; then the latest publication.
          def self.newest(group)
            group.max_by do |feature|
              [feature.dig('properties', 'status_en') == 'ended' ? 0 : 1,
               feature.dig('properties', 'publication_datetime').to_s]
            end
          end

          def initialize(key, feature)
            @key = key
            @properties = feature['properties']
            @geometry = feature['geometry']
          end

          # Every status but "ended" is a live alert, including "changed_from".
          def alert
            AlertData.new(external_key: @key, active: @properties['status_en'] != 'ended',
                          event_code: @properties['alert_code'], level_key:,
                          severity: SEVERITY.fetch(@properties['impact_en'], 'Unknown'),
                          texts: languages.index_with { |language| text(language) },
                          area_codes: [@properties['feature_id']], geometry: @geometry, **times)
          end

          private

          # A host need not have French among its locales.
          def languages
            %w[en fr].select { |language| I18n.available_locales.include?(language.to_sym) } | ['en']
          end

          # nil (an unknown level, shown first) when a non-statement carries no colour.
          def level_key
            colour = @properties['risk_colour_en'].to_s.downcase
            return colour unless colour.empty? || colour == 'none'

            'statement' if @properties['alert_type'] == 'statement'
          end

          # A field the feed leaves out in one language is shown from the English.
          def text(language)
            { 'title' => field('alert_name', language).to_s.upcase_first,
              'type_label' => type_label(language),
              'area_name' => field('feature_name', language),
              'description' => field('alert_text', language) }
          end

          def field(name, language)
            @properties["#{name}_#{language}"].presence || @properties["#{name}_en"]
          end

          def type_label(language)
            type = @properties['alert_type'].to_s
            return type.upcase_first unless %w[warning watch advisory statement].include?(type)

            I18n.t("better_together.hazard_alerts.types.#{type}", locale: language)
          end

          def times
            { issued_at: time('publication_datetime'), effective_at: time('validity_datetime'),
              ends_at: time('event_end_datetime'), expires_at: time('expiration_datetime') }
          end

          def time(name)
            Time.iso8601(@properties[name].to_s)
          rescue ArgumentError
            nil
          end
        end
      end
    end
  end
end
