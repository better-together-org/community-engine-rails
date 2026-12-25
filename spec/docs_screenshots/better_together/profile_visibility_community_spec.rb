# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_visibility_community_spec.rb
RSpec.describe 'Documentation screenshots for community profile visibility', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let!(:viewer) do
    host_platform
    find_or_create_test_user('community-viewer@example.test', 'SecureTest123!@#', :user)
  end
  let!(:person) do
    create(:better_together_person, name: 'Neighbourly Member', privacy: 'community',
                                    description: 'Happy to lend a ladder.')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    [viewer.person, person].each do |member|
      BetterTogether::BaselinePlatformMembership.call(person: member, platform: host_platform)
    end
  end

  after { Current.platform = nil }

  { 'annotated' => true, 'plain' => false }.each do |variant, annotated|
    it "captures a community profile as a platform member, #{variant}" do
      callout = { id: 'name', selector: '#profile-name', title: 'Community profile',
                  bullets: ['What a platform member sees when they share no community with the person.'] }
      callouts = annotated ? [callout] : []
      BetterTogether::CapybaraScreenshotEngine.capture(
        "profile_visibility_community_member_#{variant}", device: :both, callouts:,
                                                          metadata: { locale:, role: 'user', feature_set: 'profile_visibility',
                                                                      flow: 'profile_visibility',
                                                                      source_spec: self.class.metadata[:file_path] }
      ) do
        capybara_sign_in_user('community-viewer@example.test', 'SecureTest123!@#')
        visit better_together.person_path(person, locale:)
        expect(page).to have_css('#profile-name', text: 'Neighbourly Member', wait: 15)
      end
    end
  end
end
