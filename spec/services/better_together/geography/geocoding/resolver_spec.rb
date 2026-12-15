# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Geography::Geocoding::Resolver do
  let(:config) { BetterTogether::Geocoding::Configuration.new }
  let(:privacy) { 'public' }
  let(:address) do
    create(:better_together_address, line1: '1 Main St', city_name: 'Corner Brook',
                                     state_province_name: 'Newfoundland and Labrador',
                                     country_name: 'Canada', postal_code: 'A2H 1A1', privacy: privacy)
  end
  let(:query) { address.geocoding_string }
  let(:regional_body) { [{ 'lat' => '48.95', 'lon' => '-57.95', 'address' => { 'country_code' => 'ca' } }].to_json }
  let(:regional_url) { %r{\Ahttps://geo\.internal/search\?} }
  let(:events) { [] }
  let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:subscriber) do
    ActiveSupport::Notifications.subscribe(described_class::EVENT) { |*args| events << args.last }
  end

  def stub_default(coordinates: [49.0, -58.0])
    Geocoder::Lookup::Test.add_stub(query, [{ 'coordinates' => coordinates, 'country_code' => 'CA' }])
  end

  before do
    config.regional_override(label: 'atlantic', host: 'geo.internal', countries: %w[Canada],
                             regions: ['Newfoundland and Labrador'])
    allow(Rails).to receive(:cache).and_return(memory_cache)
    subscriber
  end

  after do
    ActiveSupport::Notifications.unsubscribe(subscriber)
    Geocoder::Lookup::Test.delete_stub(query)
  end

  describe 'with no matching override' do
    it 'uses the default geocoder and reports the default label' do
      stub_default
      other = create(:better_together_address, line1: '5 Rue', city_name: 'Paris',
                                               state_province_name: 'Ile-de-France', country_name: 'France')
      Geocoder::Lookup::Test.add_stub(other.geocoding_string, [{ 'coordinates' => [48.8, 2.3] }])

      resolution = described_class.call(other, config: config)

      expect(resolution).to have_attributes(coordinates: [48.8, 2.3], geocoder: 'default', outcome: :resolved)
    end

    it 'is a no-op configuration when nothing is registered' do
      stub_default

      resolution = described_class.call(address, config: BetterTogether::Geocoding::Configuration.new)

      expect(resolution.geocoder).to eq('default')
    end
  end

  describe 'with a matching override' do
    it 'asks the regional host, sets coordinates and labels the source' do
      request = stub_request(:get, regional_url).to_return(body: regional_body)

      resolution = described_class.call(address, config: config)

      expect(request).to have_been_requested.once
      expect(resolution).to have_attributes(coordinates: [48.95, -57.95], geocoder: 'atlantic', outcome: :resolved)
      expect([address.latitude, address.longitude]).to eq([48.95, -57.95])
    end

    it 'caches by HMAC so a repeat query makes no request and no key holds address text' do
      request = stub_request(:get, regional_url).to_return(body: regional_body)

      2.times { described_class.call(address, config: config) }

      expect(request).to have_been_requested.once
      expect(memory_cache.instance_variable_get(:@data).keys.join).not_to include('Corner')
    end

    it 'emits a notification without address text' do
      stub_request(:get, regional_url).to_return(body: regional_body)

      described_class.call(address, config: config)

      expect(events.first).to include(geocoder: 'atlantic', outcome: :resolved)
      expect(events.first.to_s).not_to include('Main St')
    end
  end

  describe 'fallback' do
    before { stub_default }

    {
      'a connection error' => ->(stub) { stub.to_raise(Errno::ECONNREFUSED) },
      'a timeout' => ->(stub) { stub.to_timeout },
      'a 503' => ->(stub) { stub.to_return(status: 503, body: 'down') },
      'a 429' => ->(stub) { stub.to_return(status: 429, body: 'slow down') },
      'a 500' => ->(stub) { stub.to_return(status: 500, body: 'oops') }
    }.each do |name, respond|
      it "falls back to the default geocoder on #{name}" do
        respond.call(stub_request(:get, regional_url))

        resolution = described_class.call(address, config: config)

        expect(resolution).to have_attributes(coordinates: [49.0, -58.0], geocoder: 'default',
                                              outcome: :fallback_resolved)
      end
    end

    it 'falls back on no match' do
      stub_request(:get, regional_url).to_return(body: '[]')

      expect(described_class.call(address, config: config).outcome).to eq(:fallback_resolved)
    end

    it 'does not fall back for a non-public record' do
      address.update!(privacy: 'private')
      stub_request(:get, regional_url).to_return(body: '[]')

      resolution = described_class.call(address, config: config)

      expect(resolution).to have_attributes(coordinates: nil, geocoder: 'atlantic', outcome: :no_match)
    end

    it 'falls back for a non-public record when the override allows it' do
      config.regional_override(label: 'atlantic', host: 'geo.internal', countries: %w[Canada],
                               fallback_non_public: true)
      address.update!(privacy: 'private')
      stub_request(:get, regional_url).to_return(body: '[]')

      expect(described_class.call(address, config: config).outcome).to eq(:fallback_resolved)
    end

    it 'raises, so the job retries, when fallback is none and the host is down' do
      config.regional_override(label: 'atlantic', host: 'geo.internal', countries: %w[Canada], fallback: :none)
      stub_request(:get, regional_url).to_raise(Errno::ECONNREFUSED)

      expect { described_class.call(address, config: config) }.to raise_error(Errno::ECONNREFUSED)
    end
  end

  describe 'where the query text comes from' do
    before { stub_request(:get, regional_url).to_return(body: '[]') }

    it 'treats a public building with a private address as non-public and does not fall back' do
      Geocoder::Lookup::Test.add_stub(query, [{ 'coordinates' => [49.0, -58.0] }])
      address.update!(privacy: 'private')
      building = create(:building, address: address, privacy: 'public')

      resolution = described_class.call(building, config: config)

      expect(resolution).to have_attributes(coordinates: nil, geocoder: 'atlantic')
    end

    it 'matches an event to an override through its located address' do
      event = create(:event, :upcoming)
      create(:locatable_location, locatable: event, location: address)
      request = stub_request(:get, regional_url).to_return(body: regional_body)

      resolution = described_class.call(event.reload, config: config)

      expect(request).to have_been_requested
      expect(resolution.geocoder).to eq('atlantic')
    end
  end
end
