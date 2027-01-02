# frozen_string_literal: true

# A provider the core specs drive directly. Set `result` or `error` before a refresh.
class FakeHazardAlertProvider < BetterTogether::HazardAlerts::Providers::Base
  SCHEME = BetterTogether::HazardAlerts::LevelScheme.new(
    [['low', 1], ['high', 2]].map do |key, rank|
      BetterTogether::HazardAlerts::LevelScheme::Level.new(
        key:, rank:, label_key: 'better_together.hazard_alerts.levels.unknown', colour: '#000000', text_colour: '#ffffff'
      )
    end
  )

  class << self
    attr_accessor :result, :error, :last_scope

    def reset!
      self.result = BetterTogether::HazardAlerts::Providers::Result.new(alerts: [], complete: true)
      self.error = nil
      self.last_scope = nil
    end
  end

  def fetch(scope)
    self.class.last_scope = scope
    raise self.class.error if self.class.error

    self.class.result
  end

  def level_scheme = SCHEME
end

module FakeHazardAlertHelpers
  # A square polygon around a point, as GeoJSON.
  def square(lng, lat, size = 0.5)
    ring = [[-size, -size], [size, -size], [size, size], [-size, size], [-size, -size]]
    { 'type' => 'Polygon', 'coordinates' => [ring.map { |dx, dy| [lng + dx, lat + dy] }] }
  end

  def alert_data(key, **attributes)
    BetterTogether::HazardAlerts::Providers::AlertData.new(
      external_key: key, texts: { 'en' => { 'title' => "Alert #{key}", 'type_label' => 'Warning' } }, **attributes
    )
  end

  def provider_returns(*alerts, complete: true)
    FakeHazardAlertProvider.result = BetterTogether::HazardAlerts::Providers::Result.new(alerts:, complete:)
  end
end

RSpec.configure do |config|
  config.include FakeHazardAlertHelpers
  config.before do
    BetterTogether::HazardAlerts::Registry.register('fake', 'FakeHazardAlertProvider')
    FakeHazardAlertProvider.reset!
  end
  config.after { BetterTogether::HazardAlerts::Registry.unregister('fake') }
end
