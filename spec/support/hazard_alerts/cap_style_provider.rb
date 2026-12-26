# frozen_string_literal: true

# Proof that the core is not tied to one service: a second provider, modelled on a US
# National Weather Service payload. No colours, CAP severity as the level, area codes and
# often no polygon. Specs only; it is not a supported provider.
class CapStyleHazardAlertProvider < BetterTogether::HazardAlerts::Providers::Base
  LEVELS = [['extreme', 4, '#7a0000'], ['severe', 3, '#a34700']].freeze
  SCHEME = BetterTogether::HazardAlerts::LevelScheme.new(
    LEVELS.map do |key, rank, colour|
      BetterTogether::HazardAlerts::LevelScheme::Level.new(
        key:, rank:, label_key: 'better_together.hazard_alerts.levels.unknown', colour:, text_colour: '#ffffff'
      )
    end
  )

  def fetch(_scope)
    body = BetterTogether::Engine.root.join('spec/fixtures/files/hazard_alerts/cap_style/alerts.json').read
    alerts = JSON.parse(body).fetch('features').map { |feature| normalize(feature) }
    BetterTogether::HazardAlerts::Providers::Result.new(alerts:, complete: true)
  end

  def level_scheme = SCHEME

  private

  def normalize(feature)
    item = feature['properties']
    BetterTogether::HazardAlerts::Providers::AlertData.new(
      **item.slice('category', 'severity', 'urgency', 'certainty').symbolize_keys,
      external_key: item['id'], level_key: item['severity'].downcase, area_codes: item.dig('geocode', 'UGC'),
      geometry: feature['geometry'], expires_at: Time.iso8601(item['expires']), texts: { 'en' => text(item) }
    )
  end

  def text(item)
    { 'title' => item['event'], 'type_label' => item['event'], 'area_name' => item['areaDesc'],
      'description' => item['description'], 'instruction' => item['instruction'] }
  end
end
