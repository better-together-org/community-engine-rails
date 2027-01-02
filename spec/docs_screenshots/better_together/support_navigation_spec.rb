# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the support navigation links',
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers
  include HostJobsSnapshotHelper

  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:host_platform) { configure_host_platform }

  def area(identifier)
    BetterTogether::NavigationArea.find_by(identifier:, platform: host_platform) ||
      create(:better_together_navigation_area, identifier:, platform: host_platform, visible: true)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    stub_host_jobs_summary
    Current.platform = host_platform
    manager
    area('platform-footer')
    host = area('platform-host')
    host.navigation_items.find_by(identifier: 'host-nav') ||
      create(:better_together_navigation_item, navigation_area: host, identifier: 'host-nav', item_type: 'dropdown')
    BetterTogether::Support::NavigationInstaller.call(host_platform)
  end

  after { Current.platform = nil }

  def locale = I18n.default_locale

  # rubocop:disable-next Metrics/ParameterLists
  def capture_both(name, selector, path, title:, note:, state:)
    ['', '_plain'].map do |suffix|
      callouts = suffix.empty? ? [{ selector:, title:, bullets: [note] }] : []
      result = BetterTogether::CapybaraScreenshotEngine.capture(
        "#{name}#{suffix}", device: :both, callouts:, metadata: { flow: name, feature: 'support' }
      ) { show(path, selector, state) }
      File.basename(result[:desktop])
    end
  end

  def show(path, selector, state)
    capybara_login_as_platform_manager
    visit path.call
    # Narrow screens fold the host sidebar away behind its toggle.
    page.execute_script("document.getElementById('hostNavSidebar')?.classList.add('show')")
    expect(page).to have_css(selector)
    expect(page).to have_css(state, wait: 10)
    page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
  end

  it 'captures the footer link' do
    shots = capture_both('support_footer_link', 'footer a[href$="/support"]',
                         -> { better_together.support_path(locale:) },
                         title: 'Get support', note: 'The footer link opens the help page.',
                         state: '#support-hub-actions')

    expect(shots).to eq(%w[support_footer_link.png support_footer_link_plain.png])
  end

  it 'captures the host sidebar link' do
    shots = capture_both('support_host_sidebar_link', '#hostNavSidebar a[href$="/support/queue"]',
                         -> { better_together.host_dashboard_path(locale:) },
                         title: 'Support queue', note: 'Host staff open the queue from the sidebar.',
                         state: '#host-jobs-summary-stats')

    expect(shots).to eq(%w[support_host_sidebar_link.png support_host_sidebar_link_plain.png])
  end
end
