# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the date-based term fields of the price form and the notes on the catalog: the stable identifiers that
# documentation screenshots and tooling target.
RSpec.describe 'Billing fixed-date prices DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, amount_cents: 3000,
                                          currency: 'USD', accepted_payment_methods: %w[cash], listed: true)
  end

  def expect_ids(*ids)
    ids.each { |id| expect(response.body).to include(%(id="#{id}")), "expected id=#{id.inspect} in the page" }
  end

  it 'exposes every field of the price form' do
    host_platform.update!(feature_gate_rollouts: { 'billing_fixed_date_terms' => 'stable' })
    sign_in steward_user

    get "/#{locale}/billing/products/#{plan.id}/prices/new"

    expect_ids('price-term-end-fields', 'price-term-end-kind', 'price-term-ends-on', 'price-term-starts-on', 'price-term-repeats',
               'price-short-first-term', 'price-min-days-left')
  end

  it 'exposes the term note in the list of prices on the plan page' do
    price = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                                   term_ends_on: Time.zone.today + 120, term_repeats: true)

    get "/#{locale}/billing/catalog/#{plan.id}"

    expect_ids(ActionView::RecordIdentifier.dom_id(price, :term_note))
  end
end
