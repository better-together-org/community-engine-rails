# frozen_string_literal: true

# Capture command (run from repo root):
#   RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec \
#     spec/docs_screenshots/better_together/oidc_identity_provider_spec.rb
#
# Documents the sign-in provider switch and the signing keys page.

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the identity provider', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) do
    configure_host_platform.tap do |record|
      record.update!(identity_provider_enabled: false, time_zone: 'America/St_Johns')
    end
  end
  let(:domains_tab_path) do
    better_together.edit_platform_path(locale: I18n.default_locale, id: platform.slug)
  end
  let(:switch_selector) { "##{ActionView::RecordIdentifier.dom_id(platform, :identity_provider)}" }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = platform
  end

  after { Current.platform = nil }

  def shoot(name, callouts:, title:, journey_step:, &)
    narrative = {
      title:, journey_step:, audience: %w[platform_manager platform_steward developer],
      callouts: callouts.map { |c| { id: c[:id], title: c[:title], description: c[:bullets].join(' ') } },
      accessibility_notes: 'Controls are labelled and described; the table scrolls in a focusable region.'
    }
    metadata = { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'identity_provider',
                 flow: name, source_spec: self.class.metadata[:file_path] }
    BetterTogether::CapybaraScreenshotEngine.capture(name, device: :both, metadata:, callouts:, narrative:, &)
    return if callouts.empty?

    BetterTogether::CapybaraScreenshotEngine.capture("#{name}_plain", device: :both, metadata:, &)
  end

  def open_domains_tab
    capybara_login_as_platform_manager
    visit domains_tab_path
    find('#platform-domains-tab').click
    expect(page).to have_css('#platform-domains.active')
  end

  it 'captures the provider switch' do # rubocop:disable RSpec/NoExpectationExample
    before_shot = ENV['SHOT_BEFORE'] == '1'
    name = before_shot ? 'oidc_provider_switch_before' : 'oidc_provider_switch'
    switch = { id: 'switch', selector: switch_selector, title: 'Sign-in for other apps',
               bullets: ['Off by default. Shows the address apps use as their provider.'] }
    callouts = before_shot ? [] : [switch]
    shoot(name, callouts:, title: 'Domains and sign-in tab',
                journey_step: 'As a platform manager, I decide whether other apps may sign people in here.') do
      open_domains_tab
    end
  end

  it 'captures the signing keys page' do
    skip 'No "before" for a new page.' if ENV['SHOT_BEFORE'] == '1'

    platform.update!(identity_provider_enabled: true)
    BetterTogether::OidcSigningKey.current_for!(platform)
    BetterTogether::OidcSigningKey.rotate!(platform)
    callouts = [
      { id: 'actions', selector: '#oidc-signing-key-actions', title: 'Rotate or replace',
        bullets: ['Rotate keeps old tokens working; replacing a leaked key withdraws them.'] },
      { id: 'keys', selector: '#oidc-signing-keys-table', title: 'Keys and status',
        bullets: ['Public key ids only. Private keys are never shown.'] }
    ]
    shoot('oidc_signing_keys', callouts:, title: 'Signing keys',
                               journey_step: 'As a platform manager, I check and rotate the signing keys.') do
      capybara_login_as_platform_manager
      visit better_together.platform_oidc_signing_keys_path(platform, locale: I18n.default_locale)
      expect(page).to have_css('#oidc-signing-keys-table tbody tr', count: 2)
    end
  end
end
