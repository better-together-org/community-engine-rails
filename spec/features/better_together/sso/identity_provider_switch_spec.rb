# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Turning a platform into a sign-in provider', :js, :no_auth, retry: 0 do
  include BetterTogether::CapybaraFeatureHelpers

  let(:platform) { configure_host_platform }
  let(:dom) { ActionView::RecordIdentifier.dom_id(platform) }

  before do
    platform.update!(identity_provider_enabled: false, time_zone: 'America/St_Johns')
    capybara_login_as_platform_manager
    # Saving the platform form republishes its stylesheet block, which needs this agreement.
    grant_content_publishing_agreement(BetterTogether::User.find_by(email: 'manager@example.test').person)
  end

  # The long-lived test database keeps unlinked stylesheet blocks that collide on save.
  def clear_stylesheet_blocks
    blocks = BetterTogether::Content::Block.where(type: 'BetterTogether::Content::Css', platform_id: platform.id)
    BetterTogether::Content::PlatformBlock.where(block_id: blocks.select(:id)).delete_all
    blocks.delete_all
  end

  # ST-1 (turn the provider on), AP-4 (off until switched on)
  it 'ST-1: a steward turns the provider on, which is off to begin with' do
    clear_stylesheet_blocks
    visit better_together.edit_platform_path(locale: I18n.default_locale, id: platform.slug)
    find('#platform-domains-tab').click

    expect(page).to have_unchecked_field("#{dom}_identity_provider_enabled")
    check "#{dom}_identity_provider_enabled"
    click_button 'Save'

    # The save redirects to the platform's public hostname, which the test browser cannot
    # resolve, so wait on the stored value rather than on the next page.
    Timeout.timeout(10) { sleep 0.2 until platform.reload.identity_provider_enabled? }
    expect(platform.reload.identity_provider_available?).to be(true)
  end

  # ST-4 (rotate keys), AL-1 (accessible)
  it 'ST-4: a steward rotates the signing key on an accessible page' do
    platform.update!(identity_provider_enabled: true)
    old = BetterTogether::OidcSigningKey.current_for!(platform)
    visit better_together.platform_oidc_signing_keys_path(platform, locale: I18n.default_locale)

    expect(page).to be_axe_clean.within('#oidc-signing-keys-table')
                                .according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
    accept_confirm { click_button id: 'rotate-oidc-signing-key-btn' }

    expect(page).to have_css('#oidc-signing-keys-table tbody tr', count: 2, wait: 10)
    expect(old.reload).to be_retiring
  end
end
