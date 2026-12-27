# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec \
#     spec/docs_screenshots/better_together/background_communities_spec.rb'
# SCREENSHOT_SUFFIX=_before names the captures when run against the code before the change.
# The expectation is inside #capture.
# rubocop:disable-next RSpec/NoExpectationExample
RSpec.describe 'Documentation screenshots for background communities', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:suffix) { ENV.fetch('SCREENSHOT_SUFFIX', '') }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:person) { manager.person }
  let(:personal) { person.community }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    role = BetterTogether::Role.find_default('community_organizer', platform: personal.platform)
    shared = create(:community, name: 'Harbour Arts Collective', privacy: 'public', creator: person)
    [personal, shared].each do |community|
      community.person_community_memberships.find_or_create_by!(member: person, role:) { |m| m.status = 'active' }
    end
  end

  after { Current.platform = nil }

  def capture(name, ready:, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      "#{name}#{suffix}", device: :both,
                          metadata: { locale:, role: 'platform_manager', feature_set: 'background_communities',
                                      flow: name, source_spec: self.class.metadata[:file_path] }
    ) do
      capybara_login_as_platform_manager
      yield
      expect(page).to have_css(ready)
    end
  end

  it 'captures the owner view of a personal community' do
    capture('background_community_show', ready: '#community-tabbed-section') do
      visit better_together.community_path(locale:, id: personal.slug)
    end
  end

  it 'captures the communities directory' do
    capture('background_community_index', ready: 'h1') do
      visit better_together.communities_path(locale:)
    end
  end

  it 'captures the profile Communities tab' do
    capture('background_community_profile_tab', ready: '#communities.active.show') do
      visit better_together.person_path(person, locale:)
      find('#communities-tab').click
    end
  end
end
