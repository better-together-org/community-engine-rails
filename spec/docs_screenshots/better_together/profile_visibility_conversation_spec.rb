# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_visibility_conversation_spec.rb
RSpec.describe 'Documentation screenshots for profile visibility in conversations', # rubocop:disable RSpec/SpecFilePathSuffix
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
    find_or_create_test_user('identity-viewer@example.test', 'SecureTest123!@#', :user)
  end
  let!(:partner) { create(:better_together_person, name: 'Quiet Partner', privacy: 'private') }
  let!(:conversation) do
    create(:better_together_conversation, title: 'Planning the garden', creator: partner,
                                          participants: [partner, viewer.person])
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def screenshot_metadata(flow:, role:)
    { locale: I18n.default_locale, role:, feature_set: 'profile_visibility', flow:,
      source_spec: self.class.metadata[:file_path] }
  end

  def capture(slug, title:, step:, selector: nil, annotated: true)
    callouts = annotated && selector ? [{ id: 'subject', selector:, title:, bullets: [step] }] : []
    BetterTogether::CapybaraScreenshotEngine.capture(
      slug, device: :both, callouts:,
            metadata: screenshot_metadata(flow: 'profile_visibility', role: 'user')
    ) do
      capybara_sign_in_user('identity-viewer@example.test', 'SecureTest123!@#')
      yield
    end
  end

  { 'annotated' => true, 'plain' => false }.each do |variant, annotated|
    it "captures the conversation header, #{variant}" do
      capture("profile_visibility_conversation_#{variant}",
              title: 'Private conversation partner', annotated:, selector: '.conversation-details .conversation-participants',
              step: 'Name and picture are shown. There is no link to the private profile.') do
        visit better_together.conversation_path(conversation, locale:)
        expect(page).to have_css('.conversation-participants', text: 'Quiet Partner')
      end
    end

    it "captures the conversation menu, #{variant}" do
      capture("profile_visibility_report_menu_#{variant}",
              title: 'Report a participant', annotated:, selector: '.conversation-report-participant',
              step: 'A partner whose profile is closed to you can still be reported.') do
        visit better_together.conversation_path(conversation, locale:)
        find('.conversation-details [data-bs-toggle="dropdown"]').click
        expect(page).to have_css('.conversation-report-participant', visible: true)
      end
    end

    it "captures the partner profile address, #{variant}" do
      capture("profile_visibility_partner_profile_#{variant}",
              title: 'Private profile address', annotated:, selector: 'main h1, #main-content h1, h1',
              step: 'What a conversation partner gets when opening the private profile.') do
        visit better_together.person_path(partner, locale:)
        expect(page).to have_css('h1')
      end
    end
  end
end
