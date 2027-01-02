# frozen_string_literal: true

require 'rails_helper'

# GV5: the secretary records an annual general meeting with its notice, attendance and quorum.
RSpec.describe 'Recording a governance meeting', :accessibility, :as_platform_manager, :js, retry: 0 do
  it 'GV5 records an AGM with notice, attendance and quorum, and shows them', :aggregate_failures do
    platform = BetterTogether::Platform.find_by(host: true)
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    community = create(:better_together_community, privacy: 'public', platform:)
    board = community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
    event = create(:better_together_event, platform:, name: 'Annual meeting', privacy: 'public')

    visit better_together.community_path(locale: I18n.default_locale, id: board.slug)
    find('#board-tab').click
    within('#new_board_meeting_form') do
      select_option = find("#new_board_meeting_event_id option[value='#{event.id}']")
      select_option.select_option
      find("#new_board_meeting_kind option[value='annual']").select_option
      fill_in 'new_board_meeting_attendance_count', with: '14'
      fill_in 'new_board_meeting_quorum_required', with: '12'
      click_button 'new_board_meeting_submit'
    end

    expect(page).to have_css('#board-tab')
    find('#board-tab').click
    expect(page).to have_css('#board-meetings-list .board-meeting-attendance', text: '14', wait: 10)
    find('#board-meetings-list summary').click
    expect(page).to be_axe_clean.within('#board').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'GV3 opens the board as it stood after an annual meeting', :aggregate_failures do
    platform = BetterTogether::Platform.find_by(host: true)
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    community = create(:better_together_community, privacy: 'public', platform:)
    board = community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, name: 'Past Director'),
                        role: BetterTogether::Role.find_default('governing_body_director', platform:),
                        starts_at: Time.utc(2024, 1, 8, 12))
    create(:better_together_governance_mandate, membership:, listed: true)
    event = create(:better_together_event, platform:, privacy: 'public', starts_at: Time.utc(2024, 3, 8, 18),
                                           ends_at: Time.utc(2024, 3, 8, 20))
    create(:better_together_governance_meeting, body: board, event:, kind: 'annual')

    visit better_together.community_path(locale: I18n.default_locale, id: board.slug)
    find('#board-tab').click
    find('#board-after-2024-03-08 summary').click

    expect(page).to have_css('#board-after-2024-03-08-table .board-member-name', text: 'Past Director')
    expect(page).to be_axe_clean.within('#board').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
