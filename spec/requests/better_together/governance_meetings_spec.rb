# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Governance meetings on the Board tab', :skip_host_setup do
  let(:platform) { configure_host_platform }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:locale) { I18n.default_locale }
  let(:event) { create(:better_together_event, platform:, privacy: 'public') }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    keeper = find_or_create_test_user('keeper@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership,
           joinable: board, member: keeper.person,
           role: BetterTogether::Role.find_default('governing_body_records_keeper', platform:))
  end

  def as_keeper = login('keeper@example.test', 'SecureTest123!@#')

  def record(**attributes)
    post better_together.community_governance_meetings_path(board, locale:),
         params: { governance_meeting: { kind: 'annual', event_id: event.id }.merge(attributes) }
  end

  def meetings = BetterTogether::GovernanceMeeting.where(body_id: board.id)

  def show_board = get(better_together.community_path(board, locale:))

  it 'records a meeting and shows attendance against quorum', :aggregate_failures do
    as_keeper
    record(attendance_count: '12', quorum_required: '10', notice_sent_on: '2026-02-01')
    show_board

    expect(meetings.sole).to have_attributes(kind: 'annual', attendance_count: 12, quorum_outcome: :met)
    expect(page_html.at_css('#board-meetings-list .board-meeting-attendance').text).to include('12', '10')
  end

  it 'updates and removes a meeting', :aggregate_failures do
    as_keeper
    record
    meeting = meetings.sole

    patch better_together.community_governance_meeting_path(board, meeting, locale:),
          params: { governance_meeting: { kind: 'special', attendance_count: '3' } }
    expect(meeting.reload).to have_attributes(kind: 'special', attendance_count: 3, event_id: event.id)

    delete better_together.community_governance_meeting_path(board, meeting, locale:)
    expect(meetings).to be_empty
  end

  it 'refuses to link a page the keeper cannot see', :aggregate_failures do
    hidden = create(:better_together_page, platform:, privacy: 'private')
    as_keeper

    record(minutes_page_id: hidden.id)

    expect(response).to have_http_status(:not_found)
    expect(meetings).to be_empty
  end

  it 'still shows the board when a linked event loses its start time' do
    create(:better_together_governance_meeting, body: board, event:)
    event.update_columns(starts_at: nil, ends_at: nil)
    as_keeper

    show_board

    expect(response).to have_http_status(:ok)
  end

  it 'does not name a linked page the keeper cannot see', :aggregate_failures do
    hidden = create(:better_together_page, platform:, privacy: 'private', title: 'Closed session notes')
    create(:better_together_governance_meeting, body: board, event:, minutes_page: hidden)
    as_keeper

    show_board

    expect(page_html.at_css('#board-meetings')).to be_present
    expect(page_html.at_css('#board-meetings').text).not_to include('Closed session notes')
  end

  it 'ignores parameters of the wrong shape', :aggregate_failures do
    as_keeper

    [{ governance_meeting: 'x' }, { governance_meeting: ['x'] }].each do |shape|
      post better_together.community_governance_meetings_path(board, locale:), params: shape
      expect(response).to have_http_status(:redirect)
    end
    expect(BetterTogether::GovernanceMeeting.where(body_id: board.id)).to be_empty
  end

  it 'shows and records nothing for a member who does not keep the records', :aggregate_failures do
    create(:better_together_governance_meeting, body: board, event:, attendance_count: 7)
    member = find_or_create_test_user('member@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership,
           joinable: board, member: member.person,
           role: BetterTogether::Role.find_default('governing_body_director', platform:))
    login('member@example.test', 'SecureTest123!@#')

    show_board
    expect(page_html.at_css('#board-meetings')).to be_nil

    expect { record(kind: 'special') }.not_to change(meetings, :count)
  end
end
