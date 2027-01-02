# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Governance blocks accessibility', :accessibility, :as_platform_manager, :js, retry: 0 do
  it 'has no WCAG 2.1 AA violations' do
    platform = BetterTogether::Platform.find_by(host: true)
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    community = create(:better_together_community, privacy: 'public', platform:)
    board = community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
    term = create(:better_together_person_community_membership,
                  joinable: board, member: create(:better_together_person, privacy: 'public'),
                  role: BetterTogether::Role.find_default('governing_body_president', platform:))
    create(:better_together_governance_mandate, membership: term, listed: true)
    page_record = create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
    %w[GovernanceRosterBlock GovernanceOfficesBlock].each_with_index do |name, position|
      block = "BetterTogether::Content::#{name}".constantize.create!(privacy: 'public', body_id: board.id)
      page_record.page_blocks.create!(block:, position:)
    end

    visit better_together.render_page_path(page_record.slug, locale: I18n.default_locale)
    expect(page).to have_css('.governance-roster .governance-holder')

    expect(page).to be_axe_clean.within('.governance-roster, .governance-offices')
                                .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
