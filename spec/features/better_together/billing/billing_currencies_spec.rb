# frozen_string_literal: true

require 'rails_helper'

# A steward chooses the platform's currencies in a multi-select (SlimSelect) and sets the default. Follows the layered-waiting
# pattern for SlimSelect (AGENTS.md).
RSpec.describe 'Billing currencies', :accessibility, :js, :skip_host_setup, retry: 0 do
  include_context 'with offline payment fixtures'
  include_context 'with billing switched on'

  before do
    configure_host_platform
    enable_offline('cash')
    capybara_login_as_platform_manager
  end

  after { host_platform.reload.update!(billing_currency_settings: {}) }

  def choose_currency(text)
    find('#billing-currencies-form .ss-main').click
    find('.ss-content .ss-search input').set(text)
    expect(page).to have_css('.ss-content .ss-option', count: 1, text: text, wait: 10)
    find('.ss-content .ss-option', text: text).click
    expect(page).to have_css('#billing-currencies-form .ss-values .ss-value', text: text, wait: 10)
    find('#billing-currencies-page h1').click
  end

  it 'enables currencies, sets the default and shows them on the payment methods page' do
    visit "/#{I18n.default_locale}/billing/currencies/edit"
    expect(page).to have_css('#billing-currencies-enabled', visible: :all, wait: 10)
    expect(page).to have_css('#billing-currencies-form .ss-main', wait: 5)

    choose_currency('CAD')
    choose_currency('EUR')
    select 'EUR', from: 'billing-currencies-primary'
    click_button 'billing-currencies-save-btn'

    expect(page).to have_content(I18n.t('better_together.billing.currencies.saved'), wait: 10)
    expect(host_platform.reload.billing_currency_settings['enabled']).to include('CAD', 'EUR')
    expect(host_platform.reload.billing_currency_settings['primary']).to eq('EUR')
    visit "/#{I18n.default_locale}/billing/processor_settings"
    expect(page).to have_css('#billing-currencies-summary-text', text: 'CAD', wait: 10)
  end

  it 'refuses to drop a currency that still has prices on sale (E19)' do
    host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD EUR], 'primary' => 'CAD' })
    create(:better_together_billing_plan, :unlinked, platform: host_platform, processor: nil, name: 'Euro supporter', currency: 'EUR',
                                                     amount_cents: 1000, listed: true, accepted_payment_methods: %w[cash])
    visit "/#{I18n.default_locale}/billing/currencies/edit"
    expect(page).to have_css('#billing-currencies-enabled', visible: :all, wait: 10)
    expect(page).to have_css('#billing-currencies-form .ss-main', wait: 5)
    find('#billing-currencies-form .ss-values .ss-value', text: 'EUR', wait: 10).find('.ss-value-delete').click
    click_button 'billing-currencies-save-btn'

    message = I18n.t('better_together.billing.currencies.errors.in_use_prices', currency: 'EUR')
    expect(page).to have_css('#billing-currencies-errors', text: message, wait: 10)
    expect(host_platform.reload.billing_currency_settings['enabled']).to include('EUR')
  end

  it 'passes the accessibility scan' do
    visit "/#{I18n.default_locale}/billing/currencies/edit"
    expect(page).to have_css('#billing-currencies-form .ss-main', wait: 10)

    expect(page).to be_axe_clean.within('#billing-currencies-form').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
