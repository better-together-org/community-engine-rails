# frozen_string_literal: true

require 'rails_helper'

# Stage 0 baseline for the staged geocoding work (#1886). These specs characterize
# today's behaviour with Geocoder's :test lookup (no network) so later stages can
# assert "no configuration means identical behaviour". They change no production code.
RSpec.describe BetterTogether::Geography::GeocodingJob do
  subject(:job) { described_class.new }

  let(:address) do
    create(:better_together_address, line1: '1 Main St', city_name: 'Corner Brook',
                                     state_province_name: 'Newfoundland and Labrador',
                                     country_name: 'Canada', postal_code: 'A2H 1A1')
  end
  let(:query) { address.geocoding_string }
  let(:provider_result) do
    {
      # Geocoder::Result::Test#coordinates comes from this key, not from latitude and longitude.
      # Without it #geocode returns nil and the job stops before saving.
      'latitude' => 48.9517, 'longitude' => -57.9474, 'coordinates' => [48.9517, -57.9474],
      'address' => '1 Main St, Corner Brook, NL, Canada',
      'state' => 'Newfoundland and Labrador', 'country' => 'Canada', 'country_code' => 'CA'
    }
  end

  before do
    Geocoder::Lookup::Test.add_stub(query, [provider_result])
    allow(Geocoder).to receive(:search).and_call_original
  end

  after { Geocoder::Lookup::Test.delete_stub(query) }

  describe '#perform with a real address' do
    it 'writes the coordinates to the address space' do
      job.perform(address)

      space = address.space.reload
      expect([space.latitude, space.longitude]).to eq([48.9517, -57.9474])
    end

    it 'stores the raw provider result under metadata["geocode"]' do
      job.perform(address)

      geocode = address.space.reload.metadata['geocode']
      expect(geocode).to include('country_code' => 'CA', 'state' => 'Newfoundland and Labrador',
                                 'latitude' => 48.9517, 'longitude' => -57.9474)
    end

    it 'marks the address as geocoded' do
      expect { job.perform(address) }.to change { address.reload.geocoded? }.from(false).to(true)
    end

    it 'sends the address geocoding string, and only that query, on every Geocoder call' do
      queries = []
      allow(Geocoder).to receive(:search).and_wrap_original do |original, q, *rest|
        queries << q
        original.call(q, *rest)
      end

      job.perform(address)

      expect(queries).not_to be_empty
      expect(queries.uniq).to eq([query])
    end

    it 'invokes hierarchy resolution after saving' do
      allow(address).to receive(:resolve_geographic_hierarchy!)

      job.perform(address)

      expect(address).to have_received(:resolve_geographic_hierarchy!)
    end
  end

  describe '#perform when the provider has no result' do
    before { Geocoder::Lookup::Test.add_stub(query, []) }

    it 'leaves the address ungeocoded and writes no metadata' do
      job.perform(address)

      expect(address.reload).not_to be_geocoded
      expect(address.space.metadata['geocode']).to be_nil
    end

    it 'does not run hierarchy resolution' do
      allow(address).to receive(:resolve_geographic_hierarchy!)

      job.perform(address)

      expect(address).not_to have_received(:resolve_geographic_hierarchy!)
    end
  end

  describe '#perform when the record is deleted first' do
    it 'logs and returns without raising' do
      allow(address).to receive(:geocode).and_raise(ActiveRecord::RecordNotFound)
      allow(Rails.logger).to receive(:info)

      expect { job.perform(address) }.not_to raise_error
      expect(Rails.logger).to have_received(:info).with(/no longer exists/)
    end
  end

  describe 'what triggers geocoding' do
    it 'builds the address geocoding string without the label or line2' do
      addr = build(:better_together_address, label: 'home', line1: '1 Main St', line2: 'Apt 4',
                                             city_name: 'Corner Brook', state_province_name: 'NL',
                                             postal_code: 'A2H 1A1', country_name: 'Canada')

      expect(addr.geocoding_string).to eq('1 Main St, Corner Brook, NL, A2H 1A1, Canada')
    end

    it 'enqueues the job when an address is created' do
      expect do
        create(:better_together_address, line1: '2 Main St', city_name: 'Corner Brook')
      end.to have_enqueued_job(described_class)
    end

    it 'does not enqueue the job while auto geocoding is suppressed' do
      expect do
        BetterTogether::Address.without_auto_geocoding do
          create(:better_together_address, line1: '3 Main St', city_name: 'Corner Brook')
        end
      end.not_to have_enqueued_job(described_class)
    end
  end
end
