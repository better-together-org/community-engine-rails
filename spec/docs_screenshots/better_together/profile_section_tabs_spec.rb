# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/profile_section_tabs_spec.rb'
RSpec.describe 'Documentation screenshots for profile page tabs', # rubocop:disable RSpec/SpecFilePathSuffix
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
                       description: 'Artists and makers around the harbour.')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def capture(name, selector:, title:, bullet:, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both,
            metadata: { locale:, role: 'platform_manager', feature_set: 'profile_sections', flow: name,
                        source_spec: self.class.metadata[:file_path] },
            callouts: [{ id: 'tabs', selector:, title:, bullets: [bullet] }],
            narrative: { title:, audience: %w[community_member developer], journey_step: title,
                         callouts: [{ id: 'tabs', title:, description: bullet }],
                         accessibility_notes: 'Tabs use the tablist pattern with named panes.' },
      &
    )
  end

  # The engine resets the session before each capture, so sign in inside it.
  def show(path, tabs)
    capybara_login_as_platform_manager
    visit path
    expect(page).to have_css(tabs)
    expect(page).to have_css('footer')
    page.execute_script('document.fonts.ready')
    page.execute_script("document.querySelector('#{tabs}').scrollIntoView({block: 'start'})")
  end

  it 'captures the community tabs' do # rubocop:disable RSpec/NoExpectationExample
    capture('profile_sections_community', selector: '#community-tabbed-section', title: 'Community page tabs',
                                          bullet: 'One tab per section this viewer may see.') do
      show(better_together.community_path(community, locale:), '#communityTabs')
    end
  end

  it 'captures the person tabs' do # rubocop:disable RSpec/NoExpectationExample
    capture('profile_sections_person', selector: '#profileTabs', title: 'Person page tabs',
                                       bullet: 'One tab per section this viewer may see.') do
      show(better_together.person_path(manager.person, locale:), '#profileTabs')
    end
  end

  it 'captures the plain community tabs' do # rubocop:disable RSpec/NoExpectationExample
    plain('profile_sections_community_plain') { show(better_together.community_path(community, locale:), '#communityTabs') }
  end

  it 'captures the plain person tabs' do # rubocop:disable RSpec/NoExpectationExample
    plain('profile_sections_person_plain') { show(better_together.person_path(manager.person, locale:), '#profileTabs') }
  end

  def plain(name, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name, device: :both, metadata: { locale:, role: 'platform_manager', feature_set: 'profile_sections', flow: name,
                                       source_spec: self.class.metadata[:file_path] }, &
    )
  end
end
