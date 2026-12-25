# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::HazardAlerts::Providers::EnvironmentCanada do
  let(:feed) { BetterTogether::Engine.root.join('spec/fixtures/files/hazard_alerts/environment_canada/alerts.json').read }
  let(:features) { JSON.parse(feed).fetch('features') }
  let(:provider) { described_class.new({ 'province' => 'NL' }) }
  let(:scope) { BetterTogether::HazardAlerts::Providers::Scope.new(points: [], area_codes: []) }
  let(:url) { %r{\Ahttps://api\.weather\.gc\.ca/collections/weather-alerts/items} }

  def stub_feed(body: feed, status: 200) = stub_request(:get, url).to_return(status:, body:)

  # The parsed alert for the first recorded feature whose properties match.
  def alert_for(**wanted)
    recorded = features.pluck('properties').find { |item| item.slice(*wanted.keys.map(&:to_s)) == wanted.stringify_keys }
    key = recorded.values_at('feature_id', 'alert_code').join(':')
    provider.fetch(scope).alerts.find { |alert| alert.external_key == key }
  end

  context 'with a recorded response' do
    before { stub_feed }

    it_behaves_like 'a hazard alert provider'

    it 'asks only for the configured province' do
      provider.fetch(scope)

      expect(a_request(:get, url).with(query: hash_including('province' => 'NL'))).to have_been_made
    end

    it 'takes the published colour as the level' do
      expect(alert_for(risk_colour_en: 'orange').level_key).to eq('orange')
      expect(alert_for(risk_colour_en: 'yellow', alert_type: 'warning').level_key).to eq('yellow')
      expect(alert_for(alert_type: 'statement').level_key).to eq('statement')
    end

    it 'treats only ended alerts as over' do
      expect(alert_for(status_en: 'ended').active).to be(false)
      expect(alert_for(status_en: 'changed_from').active).to be(true)
      expect(alert_for(status_en: 'continued').active).to be(true)
    end

    it 'keeps both official languages, the zone and the times' do
      alert = alert_for(risk_colour_en: 'orange')

      expect(alert.texts.keys).to eq(%w[en fr])
      expect(alert.texts.dig('fr', 'type_label')).to eq('Avertissement')
      expect(alert.area_codes).to eq([alert.external_key.split(':').first])
      expect(alert.expires_at).to be_a(Time)
    end
  end

  it 'says the response is incomplete when the feed has more than it returned' do
    body = JSON.parse(feed).merge('numberMatched' => 900)
    stub_request(:get, url).to_return({ body: body.to_json }, { body: body.merge('features' => []).to_json })

    expect(provider.fetch(scope).complete).to be(false)
  end

  it 'says the response is incomplete when a feature has no identity' do
    body = JSON.parse(feed)
    body['features'].first['properties'].delete('feature_id')
    stub_feed(body: body.to_json)

    expect(provider.fetch(scope).complete).to be(false)
  end

  it 'raises on an HTTP failure or an unreadable body' do
    stub_feed(status: 503)
    expect { provider.fetch(scope) }.to raise_error(BetterTogether::Weather::Http::Error)

    stub_feed(body: '<html>')
    expect { provider.fetch(scope) }.to raise_error(BetterTogether::HazardAlerts::Providers::Base::Error)
  end

  it 'stores a recorded feed end to end' do
    stub_feed
    source = create(:hazard_alerts_source, provider_key: 'environment_canada')

    BetterTogether::HazardAlerts::RefreshSource.call(source)

    live = features.count { |item| item['properties']['status_en'] != 'ended' }
    expect(source.alerts.open.count).to eq(live)
    expect(source.alerts.where.not(area: nil).count).to eq(live)
    expect(source.reload).to be_fresh
  end
end
