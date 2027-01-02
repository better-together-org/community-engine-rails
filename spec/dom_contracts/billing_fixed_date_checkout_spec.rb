# frozen_string_literal: true

require 'rails_helper'

# DOM contract for checkout, the subscription page and the subscriber page of a term that ends on a date.
RSpec.describe 'Billing fixed-date checkout DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, amount_cents: 3000,
                                          currency: 'USD', accepted_payment_methods: %w[cash], listed: true)
  end
  let!(:yearly) do
    create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                           term_ends_on: Time.zone.today + 120, term_repeats: true, amount_cents: 36_500)
  end

  def expect_ids(*ids)
    ids.each { |id| expect(response.body).to include(%(id="#{id}")), "expected id=#{id.inspect} in the page" }
  end

  it 'exposes the term note and the first-term amount at checkout' do
    sign_in buyer_user

    get "/#{locale}/billing/checkout/new?price_id=#{yearly.id}"

    expect_ids('checkout-term-note', 'checkout-first-term-amount')
  end

  it 'exposes when a yearly term renews on the subscription and subscriber pages' do
    order = place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: yearly }])
    pay_manually(order)
    follow_up
    term = order.reload.subject

    sign_in buyer_user
    get "/#{locale}/billing/subscriptions/#{term.id}"
    expect_ids('subscription-term-renews')

    sign_in steward_user
    get "/#{locale}/billing/subscribers/#{term.id}"
    expect_ids('subscriber-term-renews')
  end

  it 'exposes the roll-over choice and the catalog note when a late purchase can roll' do
    rolling = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                                     term_ends_on: Time.zone.today + 40, term_repeats: true, amount_cents: 36_500,
                                                     short_first_term: 'rollover_full', min_days_left: 92)
    sign_in buyer_user

    get "/#{locale}/billing/checkout/new?price_id=#{rolling.id}"

    expect_ids('billing-checkout-rollover-form', 'checkout-rollover-choice', 'checkout-rollover-yes', 'checkout-rollover-no',
               'checkout-rollover-update')
  end
end
