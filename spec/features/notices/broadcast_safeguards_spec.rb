# frozen_string_literal: true

require 'rails_helper'

# What must never happen to a broadcast: a wider audience than chosen, a change after hand-over, a send
# nobody can stop, or a revival from a seed packet (AC-N8, AC-N11, AC-X3).
RSpec.describe 'Broadcast safeguards', :notices, :skip_host_setup, type: :request do
  include ActiveJob::TestHelper

  let(:platform) { configure_host_platform }
  let(:locale) { I18n.default_locale }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:organizer) { notice_organizer(community, notice_member(platform, email: 'safeguard-organizer@example.test')) }
  let(:member) { notice_member(platform, email: 'safeguard-member@example.test') }
  let(:draft) do
    create(:better_together_broadcast, platform:, community:, sender: organizer.person,
                                       audience: { 'person_ids' => [member.person.id] })
  end

  before do
    Current.platform = platform
    add_notice_mailing_address(community)
    notice_community_member(community, member)
  end

  after { Current.platform = nil }

  def sender
    BetterTogether::BroadcastSender.new(draft, by: organizer.person)
  end

  def edit(person_ids)
    patch better_together.broadcast_path(draft, locale:),
          params: { broadcast: { subject_en: 'Fixed typo', person_ids: }.compact }
  end

  def pick_leaves
    BetterTogether::PersonCommunityMembership.where(joinable: community, member: member.person).destroy_all
  end

  describe 'a picked person who has left' do
    before do
      draft
      pick_leaves
      login(organizer.email, 'SecureTest123!@#')
    end

    it 'stays listed and selected on the edit form' do
      get better_together.edit_broadcast_path(draft, locale:)

      option = Nokogiri::HTML(response.body).at_css("#broadcast_person_ids option[value='#{member.person.id}']")
      expect(option['selected']).to eq('selected')
    end

    it 'refuses a save that keeps the pick, and does not widen the audience', :aggregate_failures do
      edit([member.person.id])

      expect(response).to have_http_status(:unprocessable_content)
      expect(draft.reload.audience_ids(:person_ids)).to eq([member.person.id])
    end
  end

  it 'does not apply an edit to a broadcast already handed to delivery', :aggregate_failures do
    login(organizer.email, 'SecureTest123!@#')
    sender.send_now
    edit([member.person.id])

    expect(response).not_to have_http_status(:ok)
    expect(draft.reload.subject.to_s).not_to eq('Fixed typo')
  end

  it 'puts the broadcast back when its job cannot be queued', :aggregate_failures do
    allow(BetterTogether::BroadcastDeliveryJob).to receive(:perform_later).and_raise(IOError, 'queue down')

    expect { sender.send_now }.to raise_error(IOError)
    expect(draft.reload).to have_attributes(status: 'draft', sent_by_id: nil)
  end

  it 'undoes the send when the notices cannot be queued, so a retry delivers once', :aggregate_failures do
    draft.update!(sent_by: organizer.person, status: 'sending')
    allow(Noticed::EventJob).to receive(:perform_later).and_raise(IOError, 'queue down')

    expect { BetterTogether::BroadcastDeliveryJob.new.perform(draft.id) }.to raise_error(IOError)
    expect(draft.reload.status).to eq('sending')
    expect(Noticed::Event.where(record: draft)).to be_empty
  end

  it 'lets a sender stop a broadcast left in sending' do
    draft.update!(sent_by: organizer.person, status: 'sending')

    expect { sender.cancel }.to change { draft.reload.status }.to('canceled')
  end

  it 'goes with its community when that is deleted' do
    draft

    expect { community.reload.destroy! }.to change(BetterTogether::Broadcast, :count).by(-1)
  end

  it 'is listed for hard deletion with the person who wrote it' do
    draft
    entries = BetterTogether::PersonHardDeletionInventory.call(person: organizer.person.reload).fetch(:entries)

    expect(entries.pluck(:key)).to include('person.sent_broadcasts')
  end

  it 'clears sent_by when that person is removed' do
    releaser = create(:better_together_person, platform:)
    draft.update!(sent_by: releaser)
    BetterTogether::Person.where(id: releaser.id).delete_all

    expect(draft.reload.sent_by_id).to be_nil
  end

  describe 'the seed planting rule' do
    let(:hook) { BetterTogether::Seeds::Registry.fetch(:broadcast).hook(:before_save) }

    it 'cancels a copy again when a later packet calls it a draft' do
      draft.update!(status: 'canceled')
      draft.status = 'draft'
      hook.call(draft, platform)

      expect(draft.status).to eq('canceled')
    end

    it 'never takes a sent broadcast back' do
      draft.update!(status: 'sent')
      draft.status = 'scheduled'
      hook.call(draft, platform)

      expect(draft.status).to eq('sent')
    end
  end
end
