# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/governance_blocks_spec.rb'
# The screenshot engine asserts inside each capture block.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for the governance blocks', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:board) do
    community = create(:community, name: 'Board of Directors', privacy: 'public', platform: host_platform)
    community.becomes!(BetterTogether::GoverningBody).tap(&:save!)
  end
  let(:board_page) do
    page = create(:better_together_page, title: 'Our board', privacy: 'public', published_at: 1.day.ago)
    %w[GovernanceRosterBlock GovernanceOfficesBlock].each_with_index do |name, position|
      block = "BetterTogether::Content::#{name}".constantize.create!(privacy: 'public', body_id: board.id)
      page.page_blocks.create!(block:, position:)
    end
    page
  end

  def seat(name, office)
    membership = create(:better_together_person_community_membership,
                        joinable: board, member: create(:better_together_person, name:, privacy: 'public'),
                        role: BetterTogether::Role.find_default(office, platform: host_platform),
                        starts_at: Time.utc(2025, 3, 1, 12))
    create(:better_together_governance_mandate, membership:, listed: true, kind: 'elected')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    BetterTogether::AccessControlBuilder.seed_data(platform: host_platform)
    # Communities survive the database cleanup, so earlier examples' boards would fill the footer.
    BetterTogether::GoverningBody.destroy_all
    seat('Ada Penney', 'governing_body_president')
    seat('Ben Osmond', 'governing_body_treasurer')
    seat('Cleo Hynes', 'governing_body_director')
  end

  after { Current.platform = nil }

  it 'captures the roster and the offices' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'governance_blocks', device: :both,
                           metadata: { locale:, role: 'visitor', feature_set: 'governance_blocks', flow: 'page',
                                       source_spec: self.class.metadata[:file_path] },
                           callouts: [{ id: 'roster', selector: '.governance-roster', title: 'Roster',
                                        bullets: ['Listed holders, with office and start.'] }],
                           narrative: {
                             title: 'Board page built from the governance blocks',
                             audience: %w[community_member developer],
                             journey_step: 'As a visitor, I see who is on the board and what each office does.',
                             callouts: [{ id: 'roster', title: 'Roster', description: 'Cards or a list.' }],
                             accessibility_notes: 'A list of holders and a definition list of offices.'
                           }
    ) do
      visit better_together.render_page_path(board_page.slug, locale:)
      expect(page).to have_css('.governance-roster .governance-holder', count: 3)
      page.document.synchronize(10, errors: [Capybara::ExpectationNotMet]) do
        loaded = page.evaluate_script("[...document.querySelectorAll('.governance-holder-photo')].every(i => i.complete && i.naturalWidth > 0)")
        raise Capybara::ExpectationNotMet, 'photos still loading' unless loaded
      end
      expect(page).to have_css('#footer-governing-bodies li', count: 1)
      page.document.synchronize(10, errors: [Capybara::ExpectationNotMet]) do
        raise Capybara::ExpectationNotMet, 'still fading' unless page.evaluate_script('document.getAnimations().length === 0')
      end
    end
  end
end
