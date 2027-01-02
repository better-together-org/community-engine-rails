# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::CurrencySettingsController do
  include_context 'with clean billing processors'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:password) { 'SecureTest123!@#' }
  let(:steward) { find_or_create_test_user("currency-steward-#{SecureRandom.hex(4)}@example.test", password, :platform_manager) }
  let(:member) { find_or_create_test_user("currency-member-#{SecureRandom.hex(4)}@example.test", password) }
  let(:host_platform) { BetterTogether::Platform.find_by(host: true) }

  def edit_path = better_together.edit_billing_currencies_path(locale:)
  def update_path = better_together.billing_currencies_path(locale:)

  it 'turns a visitor and a non-steward away' do
    get edit_path
    expect(response).to have_http_status(:found)

    sign_in member
    patch update_path, params: { enabled: %w[USD], primary: 'USD' }
    expect(host_platform.reload.billing_currency_settings).to eq({})
  end

  context 'as a steward' do
    before { sign_in steward }

    it 'shows a multi-select of currencies with the chosen ones selected, and the default' do
      host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD USD], 'primary' => 'USD' })

      get edit_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="billing-currencies-enabled"', 'id="billing-currencies-primary"')
      expect(response.body).to include('<option selected="selected" value="CAD">')
      expect(response.body).to include('<option selected="selected" value="USD">')
    end

    it 'saves the currencies and the default' do
      patch update_path, params: { enabled: ['', 'CAD', 'EUR'], primary: 'EUR' }

      expect(response).to redirect_to(edit_path)
      expect(host_platform.reload.billing_currency_settings).to eq('enabled' => %w[CAD EUR], 'primary' => 'EUR')
    end

    it 'says why a choice is refused and saves nothing' do
      patch update_path, params: { enabled: %w[CAD], primary: 'USD' }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t('better_together.billing.currencies.errors.primary_not_enabled'))
      expect(host_platform.reload.billing_currency_settings).to eq({})
    end

    it 'says which currency cannot be dropped while it is in use' do
      host_platform.update!(billing_currency_settings: { 'enabled' => %w[CAD USD], 'primary' => 'CAD' })
      create(:better_together_billing_price, platform: host_platform, currency: 'USD',
                                             product: create(:better_together_billing_product, platform: host_platform))

      patch update_path, params: { enabled: %w[CAD], primary: 'CAD' }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t('better_together.billing.currencies.errors.in_use_prices', currency: 'USD'))
    end
  end
end
