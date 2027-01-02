# frozen_string_literal: true

# Synthetic alerts for page, feature and screenshot specs, levelled like Environment Canada's.
module HazardAlertPageSeed
  ZONE = 'fea1-865'
  # Real public forecast zones around Corner Brook, keyed by feature id.
  ZONES = JSON.parse(File.read(File.expand_path('../../fixtures/files/hazard_alerts/environment_canada/forecast_zones.geojson',
                                                __dir__)))['features'].index_by { |zone| zone['properties']['FEATURE_ID'] }
  NEIGHBOURS = { 'Deer Lake' => 'fea1-866', 'Rocky Harbour' => 'fea1-867', 'Stephenville' => 'fea1-868' }.freeze
  LEVELS = { 'red' => ['Storm surge warning', 'Warning'], 'orange' => ['Snowfall warning', 'Warning'],
             'yellow' => ['Wind warning', 'Warning'], 'statement' => ['Special weather statement', 'Special statement'],
             nil => ['Unclassified warning', 'Warning'] }.freeze

  def seed_hazard_coverage(settlement, checked_at: Time.current)
    source = create(:hazard_alerts_source, identifier: 'eccc-nl', provider_key: 'environment_canada',
                                           config: { 'province' => 'NL' }, last_success_at: checked_at)
    create(:hazard_alerts_coverage, source:, settlement:, area_codes: [ZONE])
  end

  # Covers the communities in the neighbouring zones, so their alerts show on the region page.
  def seed_hazard_neighbours(source)
    NEIGHBOURS.each do |name, zone|
      create(:hazard_alerts_coverage, source:, settlement: create(:geography_settlement, name:), area_codes: [zone])
    end
  end

  # Draws the alert's own forecast zone.
  def seed_hazard_area(alert)
    alert.write_area!(ZONES.fetch(alert.area_codes.first, ZONES[ZONE])['geometry'])
    alert
  end

  def seed_hazard_alert(source, level_key, **attributes)
    title, type_label = LEVELS.fetch(level_key)
    area_codes = attributes.fetch(:area_codes, [ZONE])
    area_name = ZONES.fetch(area_codes.first, ZONES[ZONE])['properties']['NAME']
    texts = { 'en' => { 'title' => title, 'type_label' => type_label, 'area_name' => area_name,
                        'description' => "#{title} details.\n\nTravel may be hazardous." } }
    create(:hazard_alerts_alert, source:, level_key:, texts:, area_codes:, issued_at: 1.hour.ago,
                                 expires_at: 6.hours.from_now, last_seen_at: Time.current, **attributes)
  end
end

RSpec.configure { |config| config.include HazardAlertPageSeed, :hazard_pages }
