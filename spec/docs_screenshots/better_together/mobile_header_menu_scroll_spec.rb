# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c "RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/mobile_header_menu_scroll_spec.rb"
RSpec.describe 'Documentation screenshots for the mobile header menu', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :no_auth,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  let!(:host_platform) { configure_host_platform.tap { |platform| platform.update!(privacy: 'public') } }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    area = BetterTogether::NavigationArea.find_by(identifier: 'platform-header', platform_id: host_platform.id) ||
           create(:better_together_navigation_area, identifier: 'platform-header', platform: host_platform)
    area.update!(visible: true)
    parent = nav_item(area, 'Archive', item_type: 'dropdown')
    1.upto(12) { |number| nav_item(area, "Volume #{number}", parent_id: parent.id, position: number) }
  end

  after { Current.platform = nil }

  def nav_item(area, title, **attributes)
    create(:better_together_navigation_item, navigation_area: area, title:, url: '/en/archive', visible: true,
                                             item_type: 'link', linkable_type: nil, parent_id: nil,
                                             privacy: 'public', **attributes)
  end

  def open_submenu_and_scroll
    visit better_together.home_page_path(locale: I18n.default_locale)
    find('#top-nav .navbar-toggler').click
    find('#headerNav .dropdown-toggle', text: 'Archive').click
    expect(page).to have_css('#headerNav .dropdown-menu.show')
    page.execute_script("document.querySelector('#main-nav').scrollTop = 10000")
  end

  it 'captures the scrolled menu' do # rubocop:disable RSpec/NoExpectationExample
    metadata = { locale: I18n.default_locale, role: 'visitor', feature_set: 'mobile_header_menu',
                 flow: 'menu_scroll', source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture('mobile_header_menu_scrolled', device: :mobile, metadata:) do
      open_submenu_and_scroll
    end
  end
end
