# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Board tab accessibility', :accessibility, :as_platform_manager, :js, retry: 0 do
  it 'has no WCAG 2.1 AA violations' do
    platform = BetterTogether::Platform.find_by(host: true)
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    community = create(:better_together_community, privacy: 'public', platform:)
    board = community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, privacy: 'public'),
                        role: BetterTogether::Role.find_default('governing_body_president', platform:))
    create(:better_together_governance_mandate, membership:, listed: true)

    visit better_together.community_path(locale: I18n.default_locale, id: board.slug)
    find('#board-tab').click
    expect(page).to have_css('#board.active #board-current-table')

    expect(page).to be_axe_clean.within('#board').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)

    visit better_together.person_path(locale: I18n.default_locale, id: membership.member.slug)
    find('#service-tab').click
    expect(page).to have_css('#service.active #person-service-table')

    expect(page).to be_axe_clean.within('#service').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
