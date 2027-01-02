# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::SettlementAlerts do
  let(:settlement) { create(:geography_settlement) }
  let(:source) { create(:hazard_alerts_source, last_success_at: Time.current) }
  let(:view) { described_class.new(settlement) }

  def place(lat, lng)
    settlement.space = create(:geography_space, latitude: lat, longitude: lng)
    settlement.save!
  end

  def alert(**attributes) = create(:hazard_alerts_alert, source:, **attributes)

  it 'is not covered without a coverage' do
    expect(view.status).to eq(:not_covered)
  end

  context 'with area codes' do
    before { create(:hazard_alerts_coverage, source:, settlement:, area_codes: ['z1']) }

    it 'matches by code and orders the most serious level first, unknown before all' do
      low = alert(area_codes: ['z1'], level_key: 'low')
      high = alert(area_codes: %w[z0 z1], level_key: 'high')
      odd = alert(area_codes: ['z1'], level_key: 'purple')
      alert(area_codes: ['z2'])

      expect(view.alerts).to eq([odd, high, low])
      expect(view.status).to eq(:alerts)
    end

    it 'says clear only after a recent successful check' do
      expect(view.status).to eq(:clear)
      source.update!(last_success_at: 21.minutes.ago)

      expect(described_class.new(settlement).status).to eq(:out_of_date)
    end

    it 'keeps a stored alert while out of date, until it expires' do
      current = alert(area_codes: ['z1'], expires_at: 1.hour.from_now)
      alert(area_codes: ['z1'], expires_at: 1.minute.ago)
      alert(area_codes: ['z1'], ended_at: 1.minute.ago)
      source.update!(last_success_at: 3.hours.ago)

      expect(view.alerts).to eq([current])
      expect(view.status).to eq(:out_of_date)
    end
  end

  context 'without area codes' do
    before { create(:hazard_alerts_coverage, source:, settlement:) }

    it 'matches the settlement point against the polygon' do
      place(48.95, -57.95)
      inside = alert
      inside.write_area!(square(-57.95, 48.95))
      alert.write_area!(square(-52.7, 47.56))

      expect(view.alerts).to eq([inside])
    end

    it 'never says clear for a settlement it cannot place' do
      expect(view.status).to eq(:unconfirmed)
    end

    it 'never says clear while an active alert has no polygon to test' do
      place(48.95, -57.95)
      alert

      expect(view.status).to eq(:unconfirmed)
    end
  end

  context 'with area codes and an alert that has none' do
    before { create(:hazard_alerts_coverage, source:, settlement:, area_codes: ['z1']) }

    it 'matches it by polygon' do
      place(48.95, -57.95)
      uncoded = alert
      uncoded.write_area!(square(-57.95, 48.95))

      expect(view.alerts).to eq([uncoded])
    end

    it 'does not say clear when it cannot be placed' do
      alert

      expect(view.status).to eq(:unconfirmed)
    end
  end

  it 'shows stored alerts whose provider was removed' do
    create(:hazard_alerts_coverage, source:, settlement:, area_codes: ['z1'])
    stored = alert(area_codes: ['z1'])
    source.update_columns(provider_key: 'gone')

    expect(view.alerts).to eq([stored])
    expect(stored.level).to be_unknown
  end

  it 'lets a covered settlement be deleted' do
    create(:hazard_alerts_coverage, source:, settlement:)

    expect { settlement.destroy! }.to change(BetterTogether::HazardAlerts::Coverage, :count).by(-1)
  end

  it 'shows nothing when alerts or the source are switched off' do
    create(:hazard_alerts_coverage, source:, settlement:, area_codes: ['z1'])
    source.update!(enabled: false)

    expect(view.status).to eq(:not_covered)
  end
end
