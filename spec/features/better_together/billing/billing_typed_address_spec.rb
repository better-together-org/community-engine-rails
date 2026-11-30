# frozen_string_literal: true

require 'rails_helper'

# A first-time buyer has no saved address: they type one at checkout, the order carries it, and it is saved to their
# contact details.
RSpec.describe 'Billing checkout with a typed address', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let(:buyer_person) { find_or_create_test_user('user@example.test').person }
  let!(:plan) do
    create(:better_together_billing_plan, :unlinked, processor: nil, accepted_payment_methods: %w[cash], billing_interval: 'month',
                                                     name: 'Newcomer plan', currency: 'USD', amount_cents: 1000, listed: true)
  end

  let!(:country) { BetterTogether::Geography::Country.find_by(iso_code: 'CA') || create(:geography_country, iso_code: 'CA', name: 'Canada') }
  let!(:state) do
    BetterTogether::Geography::State.find_by(iso_code: 'CA-NL') || create(:geography_state, country:, iso_code: 'CA-NL',
                                                                                            name: 'Newfoundland and Labrador')
  end

  before do
    Current.platform = host_platform
    find_or_create_test_user('user@example.test')
    host_platform.billing_processor_settings.find_or_create_by!(processor: 'cash') do |setting|
      setting.assign_attributes(enabled: true, acknowledge: true, settings: { 'instructions' => 'At the hall' })
    end
    purchase_agreements_for(host_platform)
  end

  after { Current.platform = nil }

  def tick_agreements # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
    page.all('#billing-agreement-review .agreement-modal-link').map { |link| link[:id].delete_prefix('billing-agreement-view-') }.each do |id|
      find("#billing-agreement-view-#{id}").click
      expect(page).to have_css('#agreementModal.show #agreement_modal_frame', wait: 10)
      page.execute_script("const b = document.getElementById('agreement_modal_frame').closest('.modal-body'); " \
                          "b.scrollTop = b.scrollHeight; b.dispatchEvent(new Event('scroll', { bubbles: true }));")
      expect(page).to have_css("#billing-agreement-accept-#{id}[data-better-together-agreement-enabled='true']", visible: :all, wait: 10)
      sleep 0.5
      find('#agreementModal .modal-footer [data-bs-dismiss="modal"]').click
      expect(page).to have_no_css('#agreementModal.show', wait: 10)
      find("#billing-agreement-accept-#{id}").click
    end
  end

  it 'places the order with the address the buyer typed', :aggregate_failures do
    capybara_login_as_user
    visit "/#{locale}/billing/checkout/new?plan_id=#{plan.id}"
    click_button 'billing-checkout-review-btn'
    expect(page).to have_css('#billing-checkout-new-address', wait: 10)

    page.execute_script("document.getElementById('billing-checkout-address-select').value = 'new'")
    fill_in 'billing-checkout-address-line1', with: '12 Water Street'
    fill_in 'billing-checkout-address-postal-code', with: 'A2H 3B4'
    # The country and state are chosen from the lists; the picker sets these hidden ids, and the town can stay typed text.
    page.execute_script(<<~JS)
      document.querySelector('[name="billing_address[country_id]"]').value = '#{country.id}';
      document.querySelector('[name="billing_address[state_id]"]').value = '#{state.id}';
      document.querySelector('[name="billing_address[city_name]"]').value = 'Corner Brook';
    JS
    click_button 'billing-checkout-address-btn'
    find('#billing-checkout-method-cash', wait: 10).click
    click_button 'billing-checkout-continue-btn'
    tick_agreements
    click_button 'billing-checkout-place-btn'

    expect(page).to have_current_path(%r{/billing/orders/}, wait: 15)
    order = BetterTogether::Billing::Order.order(:created_at).last
    expect(order.billing_address).to include('line1' => '12 Water Street', 'postal_code' => 'A2H 3B4')
    expect(buyer_person.contact_detail.addresses.where(line1: '12 Water Street')).to exist
  end
end
