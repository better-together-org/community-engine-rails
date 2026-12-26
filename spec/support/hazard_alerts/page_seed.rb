# frozen_string_literal: true

# Synthetic alerts for page, feature and screenshot specs, levelled like Environment Canada's.
module HazardAlertPageSeed
  ZONE = 'fea1-865'
  LEVELS = { 'red' => ['Storm surge warning', 'Warning'], 'orange' => ['Snowfall warning', 'Warning'],
             'yellow' => ['Wind warning', 'Warning'], 'statement' => ['Special weather statement', 'Special statement'],
             nil => ['Unclassified warning', 'Warning'] }.freeze

  def seed_hazard_coverage(settlement, checked_at: Time.current)
    source = create(:hazard_alerts_source, identifier: 'eccc-nl', provider_key: 'environment_canada',
                                           config: { 'province' => 'NL' }, last_success_at: checked_at)
    create(:hazard_alerts_coverage, source:, settlement:, area_codes: [ZONE])
  end

  # A square area around Corner Brook, offset so several alerts stay distinct on a map.
  def seed_hazard_area(alert, offset = 0)
    lng = -58.0 + offset
    ring = [[lng, 48.7], [lng + 0.9, 48.7], [lng + 0.9, 49.2], [lng, 49.2], [lng, 48.7]]
    alert.write_area!({ 'type' => 'Polygon', 'coordinates' => [ring] })
    alert
  end

  def seed_hazard_alert(source, level_key, **attributes)
    title, type_label = LEVELS.fetch(level_key)
    texts = { 'en' => { 'title' => title, 'type_label' => type_label, 'area_name' => 'Corner Brook and vicinity',
                        'description' => "#{title} details.\n\nTravel may be hazardous." } }
    create(:hazard_alerts_alert, source:, level_key:, texts:, area_codes: [ZONE], issued_at: 1.hour.ago,
                                 expires_at: 6.hours.from_now, last_seen_at: Time.current, **attributes)
  end
end

RSpec.configure { |config| config.include HazardAlertPageSeed, :hazard_pages }
