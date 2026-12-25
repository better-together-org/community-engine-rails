# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CapStyleHazardAlertProvider do
  let(:provider) { described_class.new }
  let(:scope) { BetterTogether::HazardAlerts::Providers::Scope.new(points: [], area_codes: []) }

  it_behaves_like 'a hazard alert provider'

  it 'works through the unchanged core, matching by code with no polygon' do
    BetterTogether::HazardAlerts::Registry.register('cap_style', described_class.name)
    source = create(:hazard_alerts_source, provider_key: 'cap_style')
    coverage = create(:hazard_alerts_coverage, source:, area_codes: ['XXZ117'])

    travel_to(Time.iso8601('2026-01-05T09:30:00Z')) do
      BetterTogether::HazardAlerts::RefreshSource.call(source)

      expect(coverage.current_alerts.map { |alert| alert.level.key }).to eq(['severe'])
    end
  ensure
    BetterTogether::HazardAlerts::Registry.unregister('cap_style')
  end
end
