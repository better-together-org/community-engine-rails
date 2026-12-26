# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::SeedImportChannel do
  let(:platform) { create(:better_together_platform) }
  let(:signed) { Turbo::StreamsChannel.signed_stream_name([platform, :seed_import]) }

  def subscribe_as(user)
    stub_connection(current_person: user.person)
    subscribe(signed_stream_name: signed)
  end

  before { configure_host_platform }

  it 'streams to someone the import policy allows' do
    allow_any_policy = instance_double(BetterTogether::SeedImportPolicy, show?: true)
    allow(BetterTogether::SeedImportPolicy).to receive(:new).and_return(allow_any_policy)

    subscribe_as(create(:better_together_user, :confirmed))

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("seed_import_live:#{Turbo::StreamsChannel.verified_stream_name(signed)}")
  end

  it 'rejects a signed-in person without access, even with a valid stream name' do
    subscribe_as(create(:better_together_user, :confirmed))

    expect(subscription).to be_rejected
  end

  it 'sends signals only to a stream the page never signs, so Turbo\'s own channel hears nothing' do
    broadcast = described_class.broadcast_streamables(platform)

    expect { Turbo::StreamsChannel.broadcast_refresh_to(*broadcast) }
      .not_to have_broadcasted_to(Turbo::StreamsChannel.verified_stream_name(signed))
  end

  it 'rejects a tampered stream name' do
    stub_connection(current_person: create(:better_together_user, :confirmed).person)
    subscribe(signed_stream_name: "#{signed}x")

    expect(subscription).to be_rejected
  end
end
