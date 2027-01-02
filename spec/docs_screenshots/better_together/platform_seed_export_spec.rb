# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for platform seed export',
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) { configure_host_platform }
  let(:tenant) { create(:better_together_platform, type: 'BetterTogether::HostedPlatform', privacy: 'public') }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    manager = BetterTogether.user_class.find_by!(email: 'manager@example.test')
    BetterTogether::Seeds::ExportJob.perform_now(tenant.id, manager.id)
  end

  after do
    FileUtils.rm_rf(BetterTogether::Seeds::ExportJob.directory(tenant))
    Current.platform = nil
  end

  it 'captures the export card with a finished export ready to download' do
    result = capture_docs_screenshot(
      'platform_seed_export',
      flow: 'platform_seed_export',
      role: 'platform_manager',
      callouts: [
        { selector: '#seed-export', title: 'Prepare and download',
          bullets: ['Download the packet to import it when provisioning a platform on another host.',
                    'Prepare export builds a fresh packet. Only the newest one is kept.'] }
      ]
    ) do
      capybara_login_as_platform_manager
      visit platform_path(tenant, locale:)
      find('#seed-export').scroll_to(:center)
      expect(page).to have_css('#seed-export-download-btn', wait: 10)
      expect(page).to have_css('#seed-export-start-btn')
    end

    expect(result[:desktop]).to end_with('docs/screenshots/desktop/platform_seed_export.png')
    expect(result[:mobile]).to end_with('docs/screenshots/mobile/platform_seed_export.png')
  end

  private

  def capture_docs_screenshot(name, flow:, role:, callouts: [], &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      name,
      device: :both,
      metadata: {
        locale: I18n.default_locale,
        role:,
        feature_set: 'platform_seed_export',
        flow:,
        source_spec: self.class.metadata[:file_path]
      },
      callouts:,
      &
    )
  end
end
