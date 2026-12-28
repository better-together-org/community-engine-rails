# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::EventLocationChangeNotificationJob do
  let(:event) { create(:event, :upcoming) }
  let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

  before do
    allow(Rails).to receive(:cache).and_return(memory_cache)
    create(:event_attendance, event: event)
  end

  it 'uses the notifications queue' do
    expect(described_class.queue_name).to eq('notifications')
  end

  it 'delivers once when only one change was made' do
    described_class.schedule(event)
    token = memory_cache.read(described_class.token_key(event))

    expect { described_class.perform_now(event, token) }.to have_enqueued_job(Noticed::EventJob)
  end

  it 'delivers only for the latest of several rapid changes' do
    3.times { described_class.schedule(event) }
    latest = memory_cache.read(described_class.token_key(event))

    expect { described_class.perform_now(event, 'stale-token') }.not_to have_enqueued_job(Noticed::EventJob)
    expect { described_class.perform_now(event, latest) }.to have_enqueued_job(Noticed::EventJob)
  end

  it 'delivers when the cache has no token' do
    expect { described_class.perform_now(event, 'anything') }.to have_enqueued_job(Noticed::EventJob)
  end

  it 'does nothing when the event has no attendees' do
    empty = create(:event, :upcoming)

    expect { described_class.perform_now(empty, 'x') }.not_to have_enqueued_job(Noticed::EventJob)
  end
end
