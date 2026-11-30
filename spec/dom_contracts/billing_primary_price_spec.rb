# frozen_string_literal: true

require 'rails_helper'

# DOM contract for choosing a primary price on a product's or a plan's steward page. Documentation screenshots
# and tooling target these identifiers.
RSpec.describe 'Billing primary price DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with entitlement fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:plan) { create(:better_together_billing_plan, platform: host_platform, amount_cents: 1000, currency: 'CAD') }
  let!(:monthly) { plan.current_price }
  let!(:yearly) do
    plan.prices.create!(platform_id: plan.platform_id, kind: 'recurring', interval: 'year', amount_cents: 10_000, currency: 'CAD')
  end

  def expect_ids(*ids)
    ids.each { |id| expect(response.body).to include(%(id="#{id}")), "expected id=#{id.inspect} in the page" }
  end

  def dom_id(*) = ActionView::RecordIdentifier.dom_id(*)

  before { sign_in steward_user }

  it 'offers Make primary on each price that is not primary yet, and no badge' do
    get "/#{locale}/billing/plans/#{plan.id}"

    expect_ids(dom_id(plan, :prices_list), dom_id(monthly), dom_id(monthly, :make_primary_btn), dom_id(yearly, :make_primary_btn))
    expect(response.body).not_to include(dom_id(yearly, :primary_badge))
  end

  it 'badges the primary price and offers Make primary only on the others' do
    yearly.make_primary!
    get "/#{locale}/billing/plans/#{plan.id}"

    expect_ids(dom_id(yearly, :primary_badge), dom_id(monthly, :make_primary_btn))
    expect(response.body).not_to include(%(id="#{dom_id(yearly, :make_primary_btn)}"))
  end

  it 'shows the same on a product page' do
    product = create(:better_together_billing_product)
    price = create(:better_together_billing_price, product:)
    other = create(:better_together_billing_price, product:)
    price.make_primary!
    get "/#{locale}/billing/products/#{product.id}"

    expect_ids(dom_id(price, :primary_badge), dom_id(other, :make_primary_btn))
  end
end
