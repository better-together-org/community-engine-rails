# frozen_string_literal: true

require 'rails_helper'

# AC-X1: the new and changed screens at 360 px, without sideways scrolling and passing axe.
RSpec.describe 'Narrow screens', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let(:password) { 'SecureTest123!@#' }
  let(:manager) { find_or_create_test_user('manager@example.test', password, :platform_manager) }
  let(:locale) { I18n.default_locale }

  before { Current.platform = platform }

  after do
    BetterTogether.clear_adapters!(:content_monitoring)
    Current.platform = nil
  end

  def check(path)
    visit path
    expect(page).to have_css('main, .container, .container-fluid')
    overflow = page.evaluate_script('document.documentElement.scrollWidth - document.documentElement.clientWidth')
    expect(overflow).to be <= 0, "#{path} scrolls sideways by #{overflow}px"
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  it 'AC-X1 fits discussions, replies, review and settings at 360 px', :aggregate_failures do
    choose_scanner(platform)
    create(:better_together_monitoring_rule, platform:, value: 'threat', severity: 'high')
    post = create(:better_together_post, :published, :public, platform:, community:, title: 'A long discussion title')
    create(:comment, commentable: post, creator: manager.person, platform:, content: 'A reply')
    held = create(:better_together_post, :published, :public, platform:, community:, title: 'a threat')
    safety_case = BetterTogether::Report.source_monitoring.find_by!(reportable: held).safety_case
    capybara_sign_in_user(manager.email, password)
    page.current_window.resize_to(360, 800)

    [better_together.posts_path(locale:, view: 'topics'), better_together.post_path(post, locale:),
     better_together.safety_monitoring_rules_path(locale:), better_together.safety_case_path(safety_case, locale:),
     better_together.settings_path(locale:, anchor: 'preferences')].each { |path| check(path) }
    expect(page.current_path).to include('settings')
  end
end
