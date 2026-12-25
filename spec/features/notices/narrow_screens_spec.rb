# frozen_string_literal: true

require 'rails_helper'

# AC-X1: pages that gained follow buttons and notice switches fit a 360 px screen and pass axe.
RSpec.describe 'Notices on narrow screens', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let(:locale) { I18n.default_locale }

  before { Current.platform = platform }
  after { Current.platform = nil }

  def check(path)
    visit path
    expect(page).to have_css('main, .container, .container-fluid')
    overflow = page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
    expect(overflow).to be <= 0, "#{path} scrolls sideways by #{overflow}px"
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'AC-X1 fits the discussion, community and settings pages at 360 px', :aggregate_failures do
    post = create(:better_together_post, :published, :public, platform:, community:, title: 'A long discussion title')
    capybara_sign_in_user(manager.email, password)
    page.current_window.resize_to(360, 800)

    [better_together.post_path(post, locale:), better_together.community_path(community, locale:),
     better_together.settings_path(locale:, anchor: 'preferences')].each { |path| check(path) }
    expect(page.current_path).to include('settings')
  end
end
