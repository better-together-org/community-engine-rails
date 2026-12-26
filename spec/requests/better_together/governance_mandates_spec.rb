# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Board tab and terms', :skip_host_setup do
  let(:platform) { configure_host_platform }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:person) { create(:better_together_person, privacy: 'public') }
  let(:locale) { I18n.default_locale }
  let(:page_html) { Nokogiri::HTML(response.body) }

  before do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    keeper = find_or_create_test_user('keeper@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership,
           joinable: board, member: keeper.person, role: role('governing_body_records_keeper'))
  end

  def role(identifier) = BetterTogether::Role.find_default(identifier, platform:)

  def as_keeper = login('keeper@example.test', 'SecureTest123!@#')

  def record(**attributes)
    post better_together.community_governance_mandates_path(board, locale:),
         params: { governance_mandate: { member_id: person.id, role_id: role('governing_body_president').id,
                                         kind: 'elected', starts_on: '2026-01-15', listed: 'true' }.merge(attributes) }
  end

  def terms = BetterTogether::Governance::Roster.holdings(board)

  def show_board = get(better_together.community_path(board, locale:))

  it 'records a term and shows it on the board', :aggregate_failures do
    as_keeper
    record
    show_board

    expect(terms.current.map(&:member)).to eq([person])
    expect(page_html.css('#board-current-table .board-member-name').text).to include(person.name)
    expect(page_html.at_css('#new-board-term-form')).to be_present
    expect(page_html.css('#board-vacancies li').map { |item| item.text.strip }).not_to include('President')
  end

  it 'keeps the calendar day that was entered' do
    as_keeper
    record(starts_on: '2025-03-01')
    show_board

    expect(page_html.css('#board-current-table').text).to include('March 01, 2025').or include('March 1, 2025')
  end

  it 'records a past term as history', :aggregate_failures do
    as_keeper
    record(starts_on: '2020-01-01', ends_on: '2022-01-01', start_precision: 'year', end_precision: 'year',
           end_reason: 'term_ended')
    show_board

    expect(terms.former.map { |term| term.governance_mandate.end_reason }).to eq(['term_ended'])
    expect(page_html.css('#board-former-table').text).to include('2020 - 2022')
  end

  it 'ends a term', :aggregate_failures do
    as_keeper
    record
    mandate = terms.first.governance_mandate
    patch better_together.finish_community_governance_mandate_path(board, mandate, locale:),
          params: { governance_mandate: { ends_on: Date.current.iso8601, end_reason: 'resigned' } }

    expect(terms.current).to be_empty
    expect(mandate.reload.end_reason).to eq('resigned')
  end

  def finish(mandate, **attributes)
    patch better_together.finish_community_governance_mandate_path(board, mandate, locale:),
          params: { governance_mandate: { end_reason: 'resigned' }.merge(attributes) }
  end

  it 'keeps a holder until an end date still to come', :aggregate_failures do
    as_keeper
    record
    finish(terms.first.governance_mandate, ends_on: 1.month.from_now.to_date.iso8601)

    expect(terms.current.map(&:member)).to eq([person])
  end

  it 'records a term that starts and ends on one day', :aggregate_failures do
    as_keeper
    record(starts_on: '2025-03-01', ends_on: '2025-03-01')
    record(member_id: create(:better_together_person, privacy: 'public').id, starts_on: Date.current.iso8601)
    finish(terms.current.first.governance_mandate, ends_on: Date.current.iso8601)

    expect(terms.former.size).to eq(2)
    expect(terms.current).to be_empty
  end

  it 'changes nothing when a date cannot be read', :aggregate_failures do
    as_keeper
    record
    finish(terms.first.governance_mandate, ends_on: 'soon')

    expect(terms.current.size).to eq(1)
    expect(response).to have_http_status(:see_other)
  end

  it 'leaves a role that grants something to the members screen', :aggregate_failures do
    organizer = create(:better_together_person_community_membership, joinable: board, member: person,
                                                                     role: role('community_organizer'))
    mandate = create(:better_together_governance_mandate, membership: organizer)
    as_keeper
    finish(mandate, ends_on: Date.current.iso8601)

    expect(response).to have_http_status(:not_found)
    expect(organizer.reload).to be_active
  end

  it 'does not record a role that grants something' do
    as_keeper

    record(role_id: role('community_organizer').id)

    expect(terms).to be_empty
  end

  it 'refuses someone who does not keep the records', :aggregate_failures do
    find_or_create_test_user('other@example.test', 'SecureTest123!@#', :user)
    login('other@example.test', 'SecureTest123!@#')
    record

    expect(terms).to be_empty
    expect(response).not_to have_http_status(:see_other)
  end

  it 'shows visitors listed people only, with no controls', :aggregate_failures do
    listed = create(:better_together_person_community_membership, joinable: board, member: person,
                                                                  role: role('governing_body_director'))
    hidden = create(:better_together_person_community_membership, joinable: board,
                                                                  member: create(:better_together_person),
                                                                  role: role('governing_body_director'))
    create(:better_together_governance_mandate, membership: listed, listed: true)
    create(:better_together_governance_mandate, membership: hidden)
    show_board

    expect(page_html.css('#board-current-table .board-member-name').map { |cell| cell.text.strip }).to eq([person.name])
    expect(page_html.at_css('#new-board-term-form')).to be_nil
    expect(page_html.at_css('#board-vacancies')).to be_nil
  end
end
