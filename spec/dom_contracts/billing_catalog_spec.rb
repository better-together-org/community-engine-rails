# frozen_string_literal: true

require 'rails_helper'

# DOM contract for the public plan catalog: the stable identifiers that documentation screenshots and tooling target.
RSpec.describe 'Billing catalog DOM contract', type: :request do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }

  def expect_ids(*ids)
    ids.each { |id| expect(response.body).to include(%(id="#{id}")), "expected id=#{id.inspect} in the page" }
  end

  def dom_id(*) = ActionView::RecordIdentifier.dom_id(*)

  before { sub_plan.update!(listed: true) }

  it 'exposes the list, and a card, link, price and buy button per plan' do
    get "/#{locale}/billing/catalog"

    expect_ids('billing-catalog-page', 'billing-catalog-plans', dom_id(sub_plan, :catalog), dom_id(sub_plan, :catalog_link),
               dom_id(sub_plan, :catalog_price), dom_id(sub_plan, :buy))
  end

  it 'exposes the comparison table once there are two plans to compare', :aggregate_failures do
    other = create(:better_together_billing_plan, listed: true)

    get "/#{locale}/billing/catalog"

    expect_ids('billing-catalog-compare', 'billing-catalog-compare-price-label', 'billing-catalog-compare-details-label',
               dom_id(sub_plan, :compare_name), dom_id(sub_plan, :compare_price),
               dom_id(sub_plan, :compare_details), dom_id(other, :compare_buy))
  end

  it 'shows no comparison for a single plan' do
    get "/#{locale}/billing/catalog"

    expect(response.body).not_to include('billing-catalog-compare')
  end

  it 'exposes the empty note' do
    sub_plan.update!(listed: false)

    get "/#{locale}/billing/catalog"

    expect_ids('billing-catalog-empty')
  end

  it 'exposes the plan page, its price, its buy button and the way back' do
    get "/#{locale}/billing/catalog/#{sub_plan.id}"

    expect_ids('billing-catalog-plan-page', 'billing-catalog-back', dom_id(sub_plan, :catalog_price), dom_id(sub_plan, :buy))
  end

  it 'exposes the price chooser and, per price, its row, amount and buy link' do
    annual = create(:better_together_billing_price, product: sub_plan, platform: sub_plan.platform, kind: 'recurring', interval: 'year',
                                                    amount_cents: 30_000, currency: 'USD')

    get "/#{locale}/billing/catalog/#{sub_plan.id}"

    expect_ids(dom_id(sub_plan, :catalog_prices), dom_id(annual, :catalog_option), dom_id(annual, :catalog_option_price),
               dom_id(annual, :catalog_option_buy))
  end

  describe 'an extra the signed-in person cannot buy yet' do
    include_context 'with billing extras'

    it 'exposes the reason in place of the buy button' do
      price = create_extra(needs: :any_plan, listed: true)
      sign_in create(:better_together_user, :confirmed)

      get "/#{locale}/billing/catalog/products/#{price.product_id}"

      expect_ids(dom_id(price.product, :locked_reason))
      expect(response.body).not_to include(%(id="#{dom_id(price.product, :buy)}"))
    end
  end
end
