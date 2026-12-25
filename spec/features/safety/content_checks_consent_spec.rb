# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Consent to third-party content checks', :accessibility, :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:password) { 'SecureTest123!@#' }
  let(:member) { create(:better_together_user, :confirmed, password:) }
  let(:locale) { I18n.default_locale }

  before do
    Current.platform = platform
    choose_scanner(platform)
    BetterTogether::ContentMonitoring::Consent.agreement_for(platform)
    capybara_sign_in_user(member.email, password)
  end

  after { BetterTogether.clear_adapters!(:content_monitoring) }

  def expect_no_axe_violations
    expect(page).to be_axe_clean.according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end

  def open_checks
    visit better_together.settings_path(locale:)
    find_by_id('preferences-tab').click
  end

  def given?
    BetterTogether::ContentMonitoring::Consent.given?(member.person.id, platform, 'outside')
  end

  it 'AC-S10 AC-S12 says what is checked and where, off until I agree, and lets me withdraw', :aggregate_failures do
    open_checks
    expect(page).to have_text(I18n.t('better_together.content_checks.notice.third_party', name: 'Example Scanning'))
    expect(page).to have_text(I18n.t('better_together.content_checks.state_off', name: 'Example Scanning'))
    expect(given?).to be(false)
    expect_no_axe_violations

    find('#give-scanning-consent [type=submit]').click
    expect(page).to have_text(I18n.t('better_together.content_checks.given'))
    expect(given?).to be(true)

    open_checks
    expect_no_axe_violations
    find('#withdraw-scanning-consent [type=submit]').click
    expect(page).to have_text(I18n.t('better_together.content_checks.withdrawn'))
    expect(given?).to be(false)
  end

  it 'AC-S12 says it on the privacy page too' do
    visit "/#{locale}/privacy-policy"

    expect(page).to have_css('#privacy-content-checks', text: 'Example Scanning')
  end
end
