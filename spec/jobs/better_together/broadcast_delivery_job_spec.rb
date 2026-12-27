# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::BroadcastDeliveryJob, :notices do
  let(:platform) { configure_host_platform }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let!(:member) { notice_member(platform) }
  let(:broadcast) do
    create(:better_together_broadcast, platform:, sender: manager.person, sent_by: manager.person, status: 'sending')
  end

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
  end

  after { Current.platform = nil }

  it 'AC-N8 delivers once however often it runs', :aggregate_failures do
    2.times { described_class.perform_now(broadcast.id) }

    expect(Noticed::Event.where(record: broadcast).count).to eq(1)
    expect(broadcast.reload).to have_attributes(status: 'sent', recipient_count: broadcast.recipients.count)
  end

  it 'can be sent again when the worker is stopped before the notices are queued', :aggregate_failures do
    stopped = Class.new(Exception) # rubocop:disable Lint/InheritException
    allow(Noticed::EventJob).to receive(:perform_later).and_raise(stopped)

    expect { described_class.perform_now(broadcast.id) }.to raise_error(stopped)
    expect(broadcast.reload.status).to eq('sending')
    expect(Noticed::Event.where(record: broadcast)).to be_empty
  end

  it 'leaves a draft alone' do
    broadcast.update!(status: 'draft')
    described_class.perform_now(broadcast.id)

    expect(Noticed::Event.where(record: broadcast)).to be_empty
  end

  it 'cancels when the person who sent it may no longer send' do
    broadcast.update!(sent_by: member.person)
    described_class.perform_now(broadcast.id)

    expect(broadcast.reload).to be_canceled
  end

  it 'AC-N2 reaches members only, narrowed by the people picked', :aggregate_failures do
    pending_user = notice_member(platform, status: 'pending')
    broadcast.update!(audience: { 'person_ids' => [member.person.id, pending_user.person.id] })

    expect(broadcast.recipients).to contain_exactly(member.person)
  end

  it 'AC-N3 sends nothing to someone who switched the kind off, without changing the count' do
    member.person.update!(notify_on_platform_updates: false)
    described_class.perform_now(broadcast.id)

    expect(member.person.notifications.joins(:event).where(noticed_events: { record_id: broadcast.id })).to be_empty
  end
end
