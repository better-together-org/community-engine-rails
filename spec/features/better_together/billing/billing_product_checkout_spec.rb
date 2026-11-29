# frozen_string_literal: true

require 'rails_helper'

# In a real browser: a buyer opens a one-time product from the catalog, ticks an optional extra, and the order total
# and the placed order both carry the extra.
RSpec.describe 'Billing product checkout with an extra', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::BillingAddressHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:pass) { create(:better_together_billing_product, platform: host_platform, processor: nil, name: 'Welcome pass', listed: true) }
  let!(:pass_price) do
    create(:better_together_billing_price, product: pass, platform: host_platform, amount_cents: 1000, currency: 'USD')
  end
  let!(:extra) { create(:better_together_billing_product, platform: host_platform, processor: nil, name: 'Storage top-up') }
  let!(:extra_price) do
    create(:better_together_billing_price, product: extra, platform: host_platform, amount_cents: 500, currency: 'USD')
  end
  let!(:rule) { create(:better_together_billing_purchase_requirement, platform: host_platform, dependent: extra, prerequisite: pass) }
  let!(:buyer_address) { create_billing_address_for(find_or_create_test_user('user@example.test').person) }

  before do
    Current.platform = host_platform
    host_platform.billing_processor_settings.find_or_create_by!(processor: 'cash') do |setting|
      setting.assign_attributes(enabled: true, acknowledge: true, settings: { 'instructions' => 'At the hall' })
    end
    purchase_agreements_for(host_platform)
  end

  after { Current.platform = nil }

  def read_and_tick_all_agreements # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    identifiers = page.all('#billing-agreement-review .agreement-modal-link').map { |link| link[:id].delete_prefix('billing-agreement-view-') }
    identifiers.each do |identifier|
      find("#billing-agreement-view-#{identifier}").click
      expect(page).to have_css('#agreementModal.show #agreement_modal_frame', wait: 10)
      page.execute_script(<<~JS)
        const body = document.getElementById('agreement_modal_frame').closest('.modal-body');
        body.scrollTop = body.scrollHeight;
        body.dispatchEvent(new Event('scroll', { bubbles: true }));
      JS
      box = "#billing-agreement-accept-#{identifier}"
      expect(page).to have_css("#{box}[data-better-together-agreement-enabled='true']", visible: :all, wait: 10)
      sleep 0.5
      find('#agreementModal .modal-footer [data-bs-dismiss="modal"]').click
      expect(page).to have_no_css('#agreementModal.show', wait: 10)
      find(box).click
    end
  end

  it 'adds the extra to the total and to the placed order', :aggregate_failures do
    capybara_login_as_user
    visit "/#{locale}/billing/checkout/new?price_id=#{pass_price.id}"
    expect(page).to have_css('#billing-checkout-add-ons', wait: 10)
    expect(page).to have_css('#billing-checkout-summary', text: '$10.00')

    find("##{ActionView::RecordIdentifier.dom_id(extra_price, :add_on)}").check
    click_button 'billing-checkout-add-ons-btn'
    expect(page).to have_css('#billing-checkout-summary', text: '$15.00', wait: 10)
    expect(page).to be_axe_clean.within('main').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa).skipping('region')

    click_button 'billing-checkout-address-btn'
    expect(page).to have_css('#billing-checkout-continue-hint', text: 'press Continue', wait: 10)
    find('#billing-checkout-method-cash').click
    click_button 'billing-checkout-continue-btn'
    expect(page).to have_css('#billing-checkout-form', wait: 10)
    page.execute_script("document.getElementById('billing-checkout-address-select').value = '#{buyer_address.id}'")
    read_and_tick_all_agreements
    click_button 'billing-checkout-place-btn'

    expect(page).to have_current_path(%r{/billing/orders/}, wait: 15)
    order = BetterTogether::Billing::Order.order(:created_at).last
    expect(order.line_items.map(&:purchasable)).to contain_exactly(pass_price, extra_price)
    expect(order.total_cents).to eq(1500)
  end
end
