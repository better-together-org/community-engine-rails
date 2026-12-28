# frozen_string_literal: true

require 'rails_helper'

# rubocop:disable-next RSpec/DescribeClass
RSpec.describe 'Event coordinates taken from its place' do
  include ActiveJob::TestHelper

  def settlement_at(latitude, longitude)
    BetterTogether::Geography::Settlement.without_auto_geocoding do
      create(:geography_settlement).tap do |settlement|
        next unless latitude

        settlement.latitude = latitude
        settlement.longitude = longitude
        settlement.geospatial_space.space ||= settlement.space
        settlement.space.save!
        settlement.geospatial_space.save!
      end
    end
  end

  def event_at(place)
    build(:event).tap do |event|
      event.location = BetterTogether::Geography::LocatableLocation.new(location: place, locatable: event)
      event.save!
    end
  end

  def geocoding_jobs_for(event)
    enqueued_jobs.select do |job|
      job['job_class'] == 'BetterTogether::Geography::GeocodingJob' &&
        job['arguments'].first['_aj_globalid'].end_with?(event.id)
    end
  end

  it 'copies them and queues no lookup', :aggregate_failures do
    event = event_at(settlement_at(47.5646794, -52.7066964))

    reloaded = BetterTogether::Event.find(event.id)
    expect([reloaded.latitude, reloaded.longitude]).to eq([47.5646794, -52.7066964])
    expect(geocoding_jobs_for(event)).to be_empty
  end

  it 'still queues nothing, and adds no second space, when the event is edited', :aggregate_failures do
    event = event_at(settlement_at(47.5646794, -52.7066964))

    expect { BetterTogether::Event.find(event.id).update!(duration_minutes: 90) }
      .not_to change(BetterTogether::Geography::Space, :count)
    expect(geocoding_jobs_for(event)).to be_empty
  end

  it 'looks the place up when it has no coordinates yet' do
    event = event_at(settlement_at(nil, nil))

    expect(geocoding_jobs_for(event)).not_to be_empty
  end
end
