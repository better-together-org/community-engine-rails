# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::RefreshSource do
  let(:source) { create(:hazard_alerts_source) }

  def refresh(now: Time.current) = described_class.call(source.reload, now:)

  def events
    seen = []
    subscriber = ActiveSupport::Notifications.subscribe(/hazard_alerts\.better_together\z/) do |event|
      seen << event.name.split('.').first
    end
    yield
    seen
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it 'stores new alerts with their polygon and records the success' do
    provider_returns(alert_data('a', geometry: square(-57.9, 48.9), area_codes: ['z1']))

    expect(events { refresh }).to eq(['issued'])
    alert = source.alerts.sole
    expect(alert).to have_attributes(external_key: 'a', area_codes: ['z1'], ended_at: nil)
    expect(alert.reload.area).to be_present
    expect(source.reload).to be_fresh
  end

  it 'updates a changed alert and stays quiet about an unchanged one' do
    provider_returns(alert_data('a', level_key: 'low'))
    refresh

    expect(events { refresh }).to be_empty
    provider_returns(alert_data('a', level_key: 'high'))
    expect(events { refresh }).to eq(['updated'])
    expect(source.alerts.sole.level_key).to eq('high')
  end

  it 'closes alerts reported ended or no longer listed' do
    provider_returns(alert_data('a'), alert_data('b'))
    refresh
    provider_returns(alert_data('a', active: false))

    expect(events { refresh }).to contain_exactly('ended', 'ended')
    expect(source.alerts.open).to be_empty
  end

  it 'opens a new row when an ended alert is issued again' do
    provider_returns(alert_data('a'))
    refresh
    provider_returns
    refresh
    provider_returns(alert_data('a'))
    refresh

    expect(source.alerts.count).to eq(2)
    expect(source.alerts.open.count).to eq(1)
  end

  context 'when the service cannot be trusted' do
    before do
      provider_returns(alert_data('a'))
      refresh(now: 1.hour.ago)
    end

    it 'keeps every alert after an incomplete response' do
      provider_returns(complete: false)
      refresh

      expect(source.alerts.open.count).to eq(1)
      expect(source.reload).to have_attributes(last_error: 'the response was incomplete')
      expect(source).not_to be_fresh
    end

    it 'keeps every alert when the provider raises' do
      FakeHazardAlertProvider.error = BetterTogether::HazardAlerts::Providers::Base::Error.new('HTTP 503')
      refresh

      expect(source.alerts.open.count).to eq(1)
      expect(source.reload.last_error).to include('HTTP 503')
    end
  end

  it 'stores the good alerts and closes nothing when one cannot be stored' do
    provider_returns(alert_data('a'))
    refresh(now: 1.hour.ago)
    provider_returns(alert_data(''), alert_data('b'))

    refresh

    expect(source.alerts.open.pluck(:external_key)).to contain_exactly('a', 'b')
    expect(source.reload.last_error).to include('could not be stored')
    expect(source).not_to be_fresh
  end

  it 'keeps a warning whose polygon cannot be read, without an area' do
    provider_returns(alert_data('a', geometry: { 'type' => 'Polygon', 'coordinates' => 'junk' }))

    refresh

    expect(source.alerts.sole.area).to be_nil
    expect(source.reload).to be_fresh
    expect(events { refresh }).to be_empty
  end

  it 'stores what was read but closes nothing when entries were unreadable' do
    provider_returns(alert_data('a'))
    refresh
    FakeHazardAlertProvider.result =
      BetterTogether::HazardAlerts::Providers::Result.new(alerts: [alert_data('b')], complete: true, unreadable: 1)

    refresh

    expect(source.alerts.open.pluck(:external_key)).to contain_exactly('a', 'b')
    expect(source.reload.last_error).to include('unreadable')
  end

  it 'accepts a numeric identity across refreshes' do
    provider_returns(alert_data(123))
    refresh
    refresh

    expect(source.alerts.sole.external_key).to eq('123')
    expect(source.reload).to be_fresh
  end

  it 'still stores and announces when a subscriber fails' do
    failing = ActiveSupport::Notifications.subscribe('issued.hazard_alerts.better_together') { raise 'boom' }
    provider_returns(alert_data('a'), alert_data('b'))

    refresh

    expect(source.alerts.count).to eq(2)
    expect(source.reload).to have_attributes(last_error: nil)
  ensure
    ActiveSupport::Notifications.unsubscribe(failing)
  end

  it 'stores no area for a shape that is not a polygon' do
    provider_returns(alert_data('a', geometry: { 'type' => 'LineString', 'coordinates' => [[0, 0], [1, 1]] }))

    refresh

    expect(source.alerts.sole.area).to be_nil
  end

  it 'ignores a slow refresh that finishes after a newer one' do
    provider_returns(alert_data('a'))
    refresh
    provider_returns

    refresh(now: 5.minutes.ago)

    expect(source.alerts.open.count).to eq(1)
  end

  it 'still records the failure when the provider is no longer installed' do
    source.update_columns(provider_key: 'gone')

    refresh

    expect(source.reload.last_error).to include('gone')
  end

  it 'records the failure when the source was changed during the fetch' do
    loaded = source.reload
    loaded.provider_key
    BetterTogether::HazardAlerts::Source.find(source.id).update!(enabled: false)
    FakeHazardAlertProvider.error = BetterTogether::HazardAlerts::Providers::Base::Error.new('HTTP 503')

    described_class.call(loaded)

    expect(source.reload).to have_attributes(enabled: false, last_error: a_string_including('HTTP 503'))
  end

  it 'tells the provider what its coverage needs' do
    create(:hazard_alerts_coverage, source:, area_codes: ['z1'])
    refresh

    expect(FakeHazardAlertProvider.last_scope.area_codes).to eq(['z1'])
  end
end
