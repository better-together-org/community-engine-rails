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

  it 'refuses a province the feed would silently match nothing for' do
    [true, 'XX'].each do |province|
      expect { described_class.new({ 'province' => province }).fetch(scope) }
        .to raise_error(BetterTogether::HazardAlerts::Providers::Base::Error, /province/)
    end
  end

  it 'says the response is incomplete when the total changes between pages' do
    first, second = JSON.parse(feed).fetch('features').each_slice(3).first(2)
    stub_request(:get, url).to_return({ body: { features: first, numberMatched: 8 }.to_json },
                                      { body: { features: second, numberMatched: 6 }.to_json })

    expect(provider.fetch(scope).complete).to be(false)
  end

  it 'counts an ended entry and an active one for the same zone and code apart across pages' do
    active = JSON.parse(feed).fetch('features').first
    ended = active.deep_merge('id' => 'ended-copy', 'properties' => { 'status_en' => 'ended' })
    stub_request(:get, url).to_return({ body: { features: [active], numberMatched: 2 }.to_json },
                                      { body: { features: [ended], numberMatched: 2 }.to_json })

    expect(provider.fetch(scope).complete).to be(true)
  end

  it 'reports a response without its fields as unreadable' do
    stub_feed(body: '{"code":"error"}')

    expect { provider.fetch(scope) }.to raise_error(BetterTogether::HazardAlerts::Providers::Base::Error)
  end

  it 'shows English where the feed leaves French out' do
    body = JSON.parse(feed)
    body['features'].each { |item| item['properties']['alert_text_fr'] = nil }
    stub_feed(body: body.to_json)

    alert = provider.fetch(scope).alerts.first

    expect(alert.texts.dig('fr', 'description')).to eq(alert.texts.dig('en', 'description'))
  end

  it 'says the response is incomplete when the feed has more than it returned' do
    body = JSON.parse(feed).merge('numberMatched' => 900)
    stub_request(:get, url).to_return({ body: body.to_json }, { body: body.merge('features' => []).to_json })

    expect(provider.fetch(scope).complete).to be(false)
  end

  it 'refuses the province when the source is saved' do
    source = build(:hazard_alerts_source, provider_key: 'environment_canada', config: { 'province' => true })

    expect(source).not_to be_valid
    expect(source.errors[:config].join).to include('province')
  end

  it 'counts a feature with no identity and still returns the others' do
    body = JSON.parse(feed)
    body['features'].first['properties'].delete('feature_id')
    stub_feed(body: body.to_json)

    expect(provider.fetch(scope)).to have_attributes(complete: true, unreadable: 1)
    expect(provider.fetch(scope).alerts.size).to eq(body['features'].size - 1)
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
