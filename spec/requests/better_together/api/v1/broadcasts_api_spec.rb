# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::Broadcasts', :no_auth, :notices do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let!(:member) { notice_member(platform) }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:body) { { data: { type: 'broadcasts', attributes: { subject: 'Terms', body: 'Read them.' } } } }

  before do
    Current.platform = platform
    add_notice_mailing_address(platform.primary_community)
  end

  after { Current.platform = nil }

  def call(verb, path, user, payload = nil)
    headers = user ? api_auth_headers(user, token: api_sign_in_and_get_token(user)) : {}
    public_send(verb, "/api/v1/#{path}", params: payload&.to_json, headers:)
  end

  def attributes
    JSON.parse(response.body).dig('data', 'attributes')
  end

  def draft(**)
    create(:better_together_broadcast, platform:, sender: manager.person, **)
  end

  def deliver_to_member(record)
    perform_enqueued_jobs { record.notifier.deliver([member.person]) }
    record.update!(status: 'sent', sent_at: Time.current)
  end

  it 'AC-X5 lets a platform manager create, update and send with confirmation', :aggregate_failures do
    call(:post, 'broadcasts', manager, body)
    expect(response).to have_http_status(:created)
    record = BetterTogether::Broadcast.sole

    call(:patch, "broadcasts/#{record.id}", manager, { data: { attributes: { subject: 'New terms' } } })
    expect(record.reload.subject).to eq('New terms')

    call(:post, "broadcasts/#{record.id}/send", manager)
    expect(response).to have_http_status(:unprocessable_content)
    expect(record.reload).to be_draft

    call(:post, "broadcasts/#{record.id}/send", manager, { meta: { confirm: true } })
    expect(response).to have_http_status(:accepted)
    expect(record.reload).to be_sending
  end

  it 'AC-N9 schedules and cancels', :aggregate_failures do
    record = draft
    call(:post, "broadcasts/#{record.id}/schedule", manager,
         { meta: { confirm: true, scheduled_at: 2.days.from_now.iso8601 } })
    expect(record.reload).to be_scheduled

    call(:post, "broadcasts/#{record.id}/cancel", manager)
    expect(record.reload).to be_canceled
    call(:post, "broadcasts/#{record.id}/send", manager, { meta: { confirm: true } })
    expect(response).not_to have_http_status(:accepted)
  end

  it 'AC-X2 refuses signed-out people and members who may not send', :aggregate_failures do
    record = draft
    call(:post, 'broadcasts', nil, body)
    expect(response).to have_http_status(:unauthorized)
    call(:post, 'broadcasts', member, body)
    expect(response).to have_http_status(:not_found)
    call(:post, "broadcasts/#{record.id}/send", member, { meta: { confirm: true } })
    expect(response).to have_http_status(:not_found)
    call(:get, "broadcasts/#{record.id}", member)
    expect(response).to have_http_status(:not_found)
    expect(BetterTogether::Broadcast.count).to eq(1)
  end

  it 'AC-N11 limits an organizer to their community and members they can reach', :aggregate_failures do
    organizer = notice_organizer(community)
    inside = notice_community_member(community, notice_member(platform))
    inside.person.update!(privacy: 'public')
    attrs = { subject: 'Meeting', body: 'Friday.', community_id: community.id,
              audience: { person_ids: [inside.person.id] } }
    call(:post, 'broadcasts', organizer, { data: { attributes: attrs } })

    expect(response).to have_http_status(:created)
    expect(BetterTogether::Broadcast.sole.audience_ids(:person_ids)).to eq([inside.person.id])

    call(:post, 'broadcasts', organizer, body)
    expect(response).to have_http_status(:not_found)
  end

  it 'AC-N11 refuses a pick outside the reach instead of sending to everyone', :aggregate_failures do
    organizer = notice_organizer(community)
    [{ person_ids: [member.person.id] }, { community_ids: [community.id] }, { person_ids: 'all' }].each do |audience|
      attrs = { subject: 'Meeting', body: 'Friday.', community_id: community.id, audience: }
      call(:post, 'broadcasts', organizer, { data: { attributes: attrs } })
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(BetterTogether::Broadcast.count).to eq(0)
  end

  it 'AC-N12 shows recipients the message only', :aggregate_failures do
    record = draft
    deliver_to_member(record)

    call(:get, "broadcasts/#{record.id}", member)
    expect(attributes.keys).to include('subject', 'body')
    expect(attributes.keys).not_to include('audience', 'recipient_count', 'status', 'scheduled_at')

    call(:get, "broadcasts/#{record.id}", manager)
    expect(attributes.keys).to include('recipient_count', 'status')
    call(:get, 'broadcasts', member)
    expect(JSON.parse(response.body)['data'].map { |row| row['id'] }).to eq([record.id])
  end

  it 'AC-X3 does not reach a broadcast of another platform', :aggregate_failures do
    record = create(:better_together_broadcast, platform: create(:better_together_platform), sender: manager.person)

    call(:get, "broadcasts/#{record.id}", manager)
    expect(response).to have_http_status(:not_found)
    call(:post, "broadcasts/#{record.id}/send", manager, { meta: { confirm: true } })
    expect(response).to have_http_status(:not_found)
  end
end
