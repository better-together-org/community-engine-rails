# frozen_string_literal: true

require 'rails_helper'

local_only = !BetterTogether::E2E::Target.current.local?
reason = 'local only: changes settings for the whole platform, or needs the clock moved'

# Criteria that would disturb a shared app: switching billing off, tax registrations, currencies, payment methods,
# expiry and changed terms. They drive the same screens, on the local app only.
RSpec.describe 'Billing e2e: platform settings', :js, :no_auth, :skip_host_setup, retry: 0, skip: local_only && reason, type: :feature do
  include_context 'with a billing e2e world'

  before { sign_in_to_target(steward_account) }

  # Only the built-in methods and none of them set up, as on a new install.
  def switch_billing_off
    BetterTogether.clear_adapters!(BetterTogether::Billing::ADAPTER_GROUP)
    BetterTogether::Billing.register_builtin_processors!
    host_platform.billing_processor_settings.destroy_all
  end

  it 'is inert while billing is off', :aggregate_failures, story: %w[safety operability] do
    switch_billing_off
    visit_billing('plans')
    expect(page).to have_css('#billing-not-enabled-method-enabled', wait: 20)
    expect(page).to have_css('#billing-not-enabled-settings-link')

    visit_catalog_signed_out
    expect(page).to have_no_css('#billing-catalog-plans, #billing-not-enabled-page')
  end

  it 'takes a steward from nothing configured to a ready checklist', :aggregate_failures, story: %w[operability] do
    switch_billing_off
    visit_billing('plans')
    click_link 'billing-not-enabled-settings-link'
    find('#billing-processor-edit-cash').click
    find('#billing-processor-setting-cash-instructions').set('Pay at the hall')
    find('#billing-processor-enable-cash').click
    find('#billing-processor-acknowledge').click
    find('#billing-processor-setting-save-btn').click
    expect(page).to have_no_css('#billing-processor-setting-form', wait: 20)
    visit_billing('agreement_requirements')
    expect(page).to have_css('#billing-readiness-status', text: 'Ready', wait: 20)
  end

  it 'switches a payment method off and on again', story: %w[2.12] do
    [false, true].each do |enabled|
      visit_billing('processor_settings')
      find('#billing-processor-edit-cheque').click
      if enabled
        check('billing-processor-enable-cheque',
              allow_label_click: true)
      else
        uncheck('billing-processor-enable-cheque', allow_label_click: true)
      end
      click_button 'billing-processor-setting-save-btn'
      expect(page).to have_no_css('#billing-processor-setting-form', wait: 20)
      expect(host_platform.billing_processor_settings.find_by!(processor: 'cheque').enabled?).to eq(enabled)
    end
  end

  it 'adds a tax registration', story: %w[1.15 2.9] do
    visit_billing('tax_registrations')
    click_link 'billing-tax-registration-new-link'
    pick_geography(:country, 'Canada', prefix: 'billing_tax_registration')
    pick_geography(:state, 'Quebec', prefix: 'billing_tax_registration')
    fill_in 'billing-tax-registration-number', with: '987654321RT0001'
    fill_in 'billing-tax-registration-from', with: Date.current.to_s
    click_button 'billing-tax-registration-submit'
    expect_notice
    visit_billing('tax_registrations')

    expect(page).to have_css('#billing-tax-registrations-table', text: 'CA-QC')
  ensure
    host_platform.billing_tax_registrations.where(region_code: 'QC').destroy_all
  end

  it 'enables currencies and keeps one that has prices on sale', story: %w[1.15] do
    visit_billing('currencies/edit')
    find('#billing-currencies-form .ss-values .ss-value', text: 'CAD', wait: 20).find('.ss-value-delete').click
    click_button 'billing-currencies-save-btn'

    expect(page).to have_css('#billing-currencies-errors', wait: 20)
  ensure
    host_platform.reload.update!(billing_currency_settings: {})
  end

  it 'expires cash nobody confirmed in time, and tells the buyer', story: %w[2.12] do
    sign_in_to_target(buyer_account)
    order = buy_plan(cash_plan, 'cash')
    record = BetterTogether::Billing::Order.find(order[:path].split('/').last)
    record.update_columns(expires_at: 1.hour.ago) # rubocop:disable Rails/SkipsModelValidations
    record.offline_payments.update_all(expires_at: 1.hour.ago) # rubocop:disable Rails/SkipsModelValidations
    perform_enqueued_jobs { BetterTogether::Billing::ExpireOfflinePaymentsJob.perform_now }

    eventually_shows(order[:path], 'Expired', within: '.billing-order-status-badge')
    expect(page).to have_css('.billing-order-status-badge', text: 'Expired')
  end

  it 'asks a subscriber to accept changed terms from the notice', story: %w[4.12] do
    agreement = BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'subscription_agreement')
    title = agreement.title
    pay_by_cash(buyer_account, cash_plan)
    agreement.update!(title: 'Changed terms', requires_reacceptance: true)
    sign_in_to_target(buyer_account)
    visit_billing
    click_link 'billing-terms-notice-link'
    read_and_tick_all_agreements(['subscription_agreement'])
    click_button 'subscription-accept-btn'

    expect(page).to have_no_css('#billing-terms-notice', wait: 20)
  ensure
    agreement&.update!(title:, requires_reacceptance: false)
  end
end
