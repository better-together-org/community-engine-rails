# frozen_string_literal: true

require 'rails_helper'

# The Board tab: stable ids for the term tables, the vacancies and the form that records a term.
RSpec.describe 'Board tab DOM contract', :as_platform_manager, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:page_html) { Nokogiri::HTML(response.body) }

  def term(**attributes)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, privacy: 'public'),
                        role: BetterTogether::Role.find_default('governing_body_director', platform:), **attributes)
    create(:better_together_governance_mandate, membership:, listed: true)
  end

  before { BetterTogether::AccessControlBuilder.seed_data(platform:) }

  it 'names the tab, the tables, each row, the vacancies and the form', :aggregate_failures do
    current = term
    former = term(status: 'ended', starts_at: 3.years.ago, ends_at: 1.year.ago)
    get better_together.community_path(board, locale: I18n.default_locale)

    expect(page_html.at_css('#board-tab[aria-controls="board"]')).to be_present
    expect(page_html.at_css("#board-current-table ##{ActionView::RecordIdentifier.dom_id(current)}")).to be_present
    expect(page_html.at_css("#board-former-table ##{ActionView::RecordIdentifier.dom_id(former)}")).to be_present
    expect(page_html.at_css('#board-vacancies')).to be_present
    expect(page_html.at_css('#new-board-term-form #record-board-term-btn')).to be_present
  end

  it 'names the meetings list, each meeting and the forms', :aggregate_failures do
    meeting = create(:better_together_governance_meeting, body: board,
                                                          event: create(:better_together_event, platform:))
    get better_together.community_path(board, locale: I18n.default_locale)
    row = "#board-meetings-list ##{ActionView::RecordIdentifier.dom_id(meeting)}"

    expect(page_html.at_css("#{row} .board-meeting-attendance")).to be_present
    expect(page_html.at_css("#{row} .board-meeting-edit .board-meeting-remove")).to be_present
    expect(page_html.at_css('#new_board_meeting_form #new_board_meeting_submit')).to be_present
  end

  it 'names each past board by its meeting date, with row ids of its own', :aggregate_failures do
    mandate = term(starts_at: 3.years.ago)
    event = create(:better_together_event, platform:, privacy: 'public', starts_at: Time.utc(2025, 3, 8, 18),
                                           ends_at: Time.utc(2025, 3, 8, 20))
    create(:better_together_governance_meeting, body: board, event:, kind: 'annual')
    get better_together.community_path(board, locale: I18n.default_locale)
    row = ActionView::RecordIdentifier.dom_id(mandate, 'after_20250308')

    expect(page_html.at_css('#board-past-heading')).to be_present
    expect(page_html.at_css("#board-past #board-after-2025-03-08 #board-after-2025-03-08-table ##{row}")).to be_present
    ids = page_html.css('#board [id]').map { |node| node['id'] }
    expect(ids).to eq(ids.uniq)
  end

  it 'names the service tab on a profile and each term row' do
    membership = term.membership
    get better_together.person_path(membership.member, locale: I18n.default_locale)

    expect(page_html.at_css("#person-service-table ##{ActionView::RecordIdentifier.dom_id(membership, :service)}"))
      .to be_present
  end
end
