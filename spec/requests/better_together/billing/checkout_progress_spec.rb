# frozen_string_literal: true

require 'rails_helper'

# The checkout goes address, then way to pay, then agreements, and a bar says where the buyer is on it.
RSpec.describe 'Checkout progress and step order' do
  include BetterTogether::BillingAddressHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:password) { 'SecureTest123!@#' }
  let(:member) { find_or_create_test_user("progress-member-#{SecureRandom.hex(4)}@example.test", password) }
  let(:buyer_address) { create_billing_address_for(member.person) }
  let(:price) do
    create(:better_together_billing_price, product: create(:better_together_billing_product, platform: host_platform),
                                           currency: 'USD', amount_cents: 2500)
  end
  let(:page) { Nokogiri::HTML(response.body) }

  before do
    host_platform.billing_processor_settings.create!(processor: 'cash', enabled: true, acknowledge: true,
                                                     settings: { 'instructions' => 'At the hall' })
    BetterTogether::Billing::PurchaseAgreementSeeds.call(host_platform).each_value { |agreement| agreement.update!(lifecycle_state: 'active') }
    sign_in member
  end

  def checkout(**params) = get better_together.new_billing_checkout_path(locale:, price_id: price.id, **params)
  def current_step = page.at_css('#billing-checkout-progress li[aria-current="step"]')&.[]('id')

  describe 'before an address is chosen' do
    it 'starts on the review step, with only a way on to the address', :aggregate_failures do
      checkout

      expect(page.at_css('#billing-checkout-review-btn')).to be_present
      expect(page.at_css('#billing-checkout-address-form')).to be_nil
      expect(page.at_css('#billing-checkout-method-form')).to be_nil
      expect(page.at_css('#billing-checkout-form')).to be_nil
      expect(current_step).to eq('step-progress-review')
    end

    it 'shows only the address on the address step, with a way back to the order', :aggregate_failures do
      checkout(step: 'address')

      expect(page.at_css('#billing-checkout-address-form #billing-checkout-address')).to be_present
      expect(page.at_css('#billing-checkout-change-order')).to be_present
      expect(page.at_css('#billing-checkout-quantity-form, #billing-checkout-add-ons-form')).to be_nil
      expect(current_step).to eq('step-progress-address')
    end

    it 'ignores a payment method sent without an address' do
      checkout(payment_method: 'cash')

      expect(page.at_css('#billing-checkout-form')).to be_nil
    end

    it 'does not take an address that is not the buyer\'s' do
      stranger = create_billing_address_for(create(:better_together_person))
      checkout(billing_address_id: stranger.id)

      expect(page.at_css('#billing-checkout-method-form')).to be_nil
      expect(current_step).to eq('step-progress-address')
    end

    it 'does not take a new address without its country and state' do
      checkout(billing_address_id: 'new', billing_address: { line1: '1 Main St' })

      expect(page.at_css('#billing-checkout-method-form')).to be_nil
    end
  end

  describe 'once an address is chosen' do
    it 'offers the ways to pay, carries the address, and is on the method step', :aggregate_failures do
      checkout(billing_address_id: buyer_address.id)

      expect(page.at_css('#billing-checkout-method-cash')).to be_present
      expect(page.at_css('#billing-checkout-method-form input[name="billing_address_id"]')['value']).to eq(buyer_address.id)
      expect(current_step).to eq('step-progress-method')
      expect(page.css('#billing-checkout-progress li.step-progress-done').map do |li|
        li['id']
      end).to eq(%w[step-progress-review step-progress-address])
    end

    it 'takes a new address with its country and state, and carries it to the form that places the order', :aggregate_failures do
      address = create_billing_address_for(member.person)
      fields = { line1: '2 Water St', postal_code: 'A1A 1A1', country_id: address.country_id, state_id: address.state_id }
      checkout(billing_address_id: 'new', billing_address: fields)

      expect(page.at_css('#billing-checkout-method-form input[name="billing_address[line1]"]')['value']).to eq('2 Water St')
      expect(page.at_css('#billing-checkout-method-form input[name="billing_address[state_id]"]')['value']).to eq(address.state_id)
    end
  end

  describe 'once a way to pay is chosen' do
    it 'shows the agreements with the address carried, and is on the agreements step', :aggregate_failures do
      checkout(billing_address_id: buyer_address.id, payment_method: 'cash')

      expect(page.at_css('#billing-checkout-form input[name="billing_address_id"]')['value']).to eq(buyer_address.id)
      expect(page.at_css('#billing-checkout-form #billing-checkout-address')).to be_nil
      expect(current_step).to eq('step-progress-agreements')
    end
  end

  describe 'a free order' do
    let(:price) do
      create(:better_together_billing_price, product: create(:better_together_billing_product, platform: host_platform), currency: 'USD',
                                             amount_cents: 0)
    end

    it 'has no address or payment method step' do
      checkout

      expect(page.css('#billing-checkout-progress li').map do |li|
        li['id']
      end).to eq(%w[step-progress-review step-progress-agreements step-progress-pay step-progress-done])
    end
  end
end
