# frozen_string_literal: true

require 'rails_helper'

# SUP-X1 and SUP-X2: each audience reaches its support pages from the home page in three clicks or
# fewer, and those pages fit a 430 px screen and pass an accessibility scan.
RSpec.describe 'Finding support', :js, :skip_host_setup, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:host_platform) { configure_host_platform }
  let(:manager) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
  let(:member) { find_or_create_test_user('user@example.test', 'SecureTest123!@#', :user) }
  let!(:support_request) do
    create(:better_together_support_request, platform: host_platform, requester: member.person, subject: 'Please help')
  end

  before do
    BetterTogether::NavigationArea.find_by(identifier: 'platform-footer', platform: host_platform) ||
      create(:better_together_navigation_area, identifier: 'platform-footer', platform: host_platform, visible: true)
    BetterTogether::Support::NavigationInstaller.call(host_platform)
    manager
  end

  def home = visit(better_together.home_page_path(locale: I18n.default_locale))

  def open_account_menu = find('#userNavbarDropdownMenuLink').click

  def expect_usable(selector)
    expect(page).to have_css(selector)
    expect(page).to be_axe_clean.within(selector).according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    expect_fits_phone
  end

  def expect_fits_phone
    page.current_window.resize_to(430, 900)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    page.current_window.resize_to(1400, 1400)
  end

  it 'takes a visitor from the footer to the public form in two clicks' do
    home
    # Navigation links carry the platform's public address, which is not the test server's.
    visit URI(find('footer a', text: 'Get support')[:href]).path
    expect_usable('#support-hub')

    find('#public-support-btn').click
    expect_usable('#new-public-support-request')
  end

  it 'takes a member to a new request and to an existing thread' do
    capybara_login_as_user
    home
    open_account_menu
    find('#nav-help-and-support').click
    expect_usable('#support-hub')

    find('#new-support-request-btn').send_keys(:enter)
    expect_usable('#new-support-request')

    find('#support-hub-link').click
    find('#my-support-requests-link').click
    click_link 'Please help'
    expect_usable("##{ActionView::RecordIdentifier.dom_id(support_request)}")
  end

  it 'takes support staff to a request and to what was asked of the operator' do
    capybara_login_as_platform_manager
    home
    open_account_menu
    find('#nav-support-queue').click
    expect_usable('#support-queue')

    click_link 'Please help'
    expect_usable("##{ActionView::RecordIdentifier.dom_id(support_request, :staff)}")

    find('#support-queue-link').click
    find('#support-queue-operator-tab').click
    expect_usable('#support-operator-queue')
  end
end
