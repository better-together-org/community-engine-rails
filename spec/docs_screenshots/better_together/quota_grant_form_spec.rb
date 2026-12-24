# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the new quota grant form',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) { configure_host_platform }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  it 'captures the owner pickers' do
    result = capture_docs_screenshot(
      'quota_grant_form',
      flow: 'platform_quota_grants', role: 'platform_manager',
      callouts: [{ selector: '#quota_grant_person_id + .ss-main, #quota_grant_person_id', title: 'Who gets the higher limit',
                   bullets: ['Pick a person or a community to match the owner type.'] }]
    ) do
      capybara_login_as_platform_manager
      visit new_platform_quota_grant_path(host_platform, locale:)
      expect(page).to have_css('#quota_grant_person_id', visible: :all, wait: 10)
      expect(page).to have_css('#quota_grant_community_id', wait: 5)
    end

    expect(result[:desktop]).to end_with('docs/screenshots/desktop/quota_grant_form.png')
  end

  def capture_docs_screenshot(name, flow:, role:, callouts: [], &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name,
      device: :both,
      metadata: {
        locale: I18n.default_locale,
        role:,
        feature_set: 'quota_grant_form',
        flow:,
        source_spec: self.class.metadata[:file_path]
      },
      callouts:,
      &
    )
  end
end
