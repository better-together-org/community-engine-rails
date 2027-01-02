# frozen_string_literal: true

require 'rails_helper'

# What a visitor reads on a catalog page before buying: how a subscription continues, and the refund policy once one is in force.
RSpec.describe 'Billing catalog storefront text' do # rubocop:disable RSpec/DescribeClass
  include_context 'with entitlement fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let!(:monthly) { sub_plan.tap { |plan| plan.update!(listed: true) } }
  let(:policy) do
    purchase_agreements_for(host_platform)
    BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'refund_policy')
  end

  it 'says a recurring plan renews until the buyer cancels' do
    get better_together.billing_catalog_plan_path(monthly, locale:)

    expect(response.body).to include(%(id="#{ActionView::RecordIdentifier.dom_id(monthly, :catalog_until_cancelled)}"))
  end

  it 'shows no refund policy while it is still a draft' do
    policy.update!(lifecycle_state: 'draft')

    get better_together.billing_catalog_plan_path(monthly, locale:)

    expect(response.body).not_to include('billing-catalog-refund-policy')
  end

  it 'shows the refund policy, to a visitor too, once it is in force', :aggregate_failures do
    policy.update!(lifecycle_state: 'active')

    get better_together.billing_catalog_plan_path(monthly, locale:)

    expect(response.body).to include('id="billing-catalog-refund-policy"', 'id="billing-catalog-refund-policy-view"')
  ensure
    policy.update!(lifecycle_state: 'draft') # the test database is not reset between examples
  end
end
