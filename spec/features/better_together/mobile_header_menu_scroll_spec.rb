# frozen_string_literal: true

require 'rails_helper'

# On a phone, a header menu with an open submenu is taller than the screen: the menu itself must scroll, also under
# a host stylesheet that makes the header sticky.
RSpec.describe 'Mobile header menu scrolling', :js, :no_auth, :skip_host_setup, retry: 0 do
  let(:host_platform) { configure_host_platform.tap { |platform| platform.update!(privacy: 'public') } }

  before do
    Current.platform = host_platform
    area = BetterTogether::NavigationArea.find_by(identifier: 'platform-header', platform_id: host_platform.id) ||
           create(:better_together_navigation_area, identifier: 'platform-header', platform: host_platform)
    area.update!(visible: true)
    parent = nav_item(area, 'Archive', item_type: 'dropdown')
    1.upto(12) { |number| nav_item(area, "Volume #{number}", parent_id: parent.id, position: number) }
  end

  after do
    page.current_window.resize_to(1280, 900)
    Current.platform = nil
  end

  def nav_item(area, title, **attributes)
    create(:better_together_navigation_item, navigation_area: area, title:, url: '/en/archive', visible: true,
                                             item_type: 'link', linkable_type: nil, parent_id: nil, privacy: 'public', **attributes)
  end

  def make_header_sticky
    page.execute_script(<<~JS)
      const style = document.createElement('style');
      style.textContent = '#main-nav { position: sticky; top: 0; z-index: 1000; }';
      document.head.appendChild(style);
    JS
  end

  def open_menu
    find('#top-nav .navbar-toggler').click
    expect(page).to have_css('#headerNav.show')
  end

  def open_submenu
    page.current_window.resize_to(390, 600)
    visit better_together.home_page_path(locale: I18n.default_locale)
    make_header_sticky
    open_menu
    find('#headerNav .dropdown-toggle', text: 'Archive').click
    expect(page).to have_css('#headerNav .dropdown-menu.show')
  end

  it 'scrolls the menu to its last item without scrolling the page', :aggregate_failures do
    open_submenu

    result = page.evaluate_script(<<~JS)
      (function(){ const header = document.querySelector('#main-nav');
        const last = Array.from(header.querySelectorAll('#headerNav .dropdown-menu.show a')).pop();
        last.scrollIntoView({ block: 'nearest' });
        const box = last.getBoundingClientRect();
        return { height: header.getBoundingClientRect().height, scrolled: header.scrollTop, bottom: box.bottom, screen: window.innerHeight, page: window.scrollY }; })()
    JS

    expect(result['height']).to be >= result['screen'] - 1
    expect(result['scrolled']).to be > 0
    expect(result['bottom']).to be <= result['screen'] + 1
    expect(result['page']).to eq(0)
  end
end
