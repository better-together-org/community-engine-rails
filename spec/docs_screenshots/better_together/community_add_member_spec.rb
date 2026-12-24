# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/community_add_member_spec.rb'
# The capture engine asserts the page inside its block, which the cop cannot see.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for adding a community member', # rubocop:disable RSpec/SpecFilePathSuffix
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
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:community) do
    create(:community, name: 'Harbour Arts Collective', privacy: 'public', creator: manager.person,
                       description: 'A volunteer collective running the harbour arts programme.')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    create(:person, name: 'Jordan Rowe', privacy: 'public')
  end

  after { Current.platform = nil }

  def metadata(flow)
    { locale:, role: 'platform_manager', feature_set: 'community_add_member', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def open_add_member_modal
    capybara_login_as_platform_manager
    visit better_together.community_path(locale:, id: community.slug)
    find('#members-tab').click
    # Without the fade the modal is in place when the shot is taken.
    page.execute_script("document.querySelector('#addMemberModal').classList.remove('fade')")
    find('[data-bs-target="#addMemberModal"]').click
    expect(page).to have_css('#addMemberModal.show #member_select .ss-main')
  end

  it 'captures the add member modal' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'community_add_member', device: :both, metadata: metadata('add_member'),
                              callouts: [
                                { id: 'person', selector: '#addMemberModal .modal-content', title: 'Person',
                                  bullets: ['Lists only people you may pick.'] }
                              ],
                              narrative: {
                                title: 'Community page, add member',
                                audience: %w[community_organizer developer],
                                journey_step: 'As an organizer, I add someone I can see to my community.',
                                callouts: [
                                  { id: 'person', title: 'Person',
                                    description: "Platform managers see the platform's members; others see who they may see." }
                                ],
                                accessibility_notes: 'The select has a visible label.'
                              }
    ) { open_add_member_modal }
  end

  it 'captures the plain add member modal' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'community_add_member_plain', device: :both, metadata: metadata('add_member_plain')
    ) { open_add_member_modal }
  end
end
