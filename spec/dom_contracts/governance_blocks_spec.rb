# frozen_string_literal: true

require 'rails_helper'

# The governance blocks: stable classes and ids for each holder and office.
RSpec.describe 'Governance blocks DOM contract', :skip_host_setup, type: :request do # rubocop:disable RSpec/DescribeClass
  let(:platform) { configure_host_platform.tap { |record| record.update!(privacy: 'public') } }
  let(:board) do
    community = create(:better_together_community, privacy: 'public', platform:)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end

  def page_html = Nokogiri::HTML(response.body)

  it 'names each holder and each office', :aggregate_failures do
    BetterTogether::AccessControlBuilder.seed_data(platform:)
    role = BetterTogether::Role.find_default('governing_body_president', platform:)
    term = create(:better_together_person_community_membership,
                  joinable: board, member: create(:better_together_person, privacy: 'public'), role:)
    create(:better_together_governance_mandate, membership: term, listed: true)
    roster = BetterTogether::Content::GovernanceRosterBlock.create!(privacy: 'public', body_id: board.id)
    offices = BetterTogether::Content::GovernanceOfficesBlock.create!(privacy: 'public', body_id: board.id)
    page = create(:better_together_page, privacy: 'public', published_at: 1.day.ago)
    [roster, offices].each_with_index { |block, position| page.page_blocks.create!(block:, position:) }

    get better_together.render_page_path(page.slug, locale: I18n.default_locale)

    expect(page_html.at_css(".governance-roster ##{ActionView::RecordIdentifier.dom_id(term, :holder)}")).to be_present
    expect(page_html.at_css('.governance-offices dt.governance-office-name[id]')).to be_present
  end
end
