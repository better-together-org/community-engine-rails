# frozen_string_literal: true

require 'rails_helper'

# Faults found by walking billing in a browser: a product page that crashed, a plan's "Also accept" ticks that
# checkout ignored, and plans listed twice or among the one-off products.
RSpec.describe 'Billing screens found broken in a browser' do # rubocop:disable RSpec/DescribeClass
  include_context 'with offline payment fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:plan) do
    create(:better_together_billing_plan, platform: host_platform, processor: nil, processor_price_id: nil, processor_product_id: nil,
                                          billing_interval: 'month', amount_cents: 3000, currency: 'USD',
                                          accepted_payment_methods: %w[cash], listed: true)
  end
  let(:product) { create(:better_together_billing_product, platform: host_platform, name: 'Storage top-up') }

  before do
    enable_offline('cash')
    enable_offline('cheque')
    sign_in steward_user
  end

  describe 'the product page' do
    # Host apps load Rails defaults, which add an unsaved Price to `product.prices` as soon as it is built.
    before do
      allow(BetterTogether::Billing::Price).to receive(:has_many_inversing).and_return(true)
    end

    it 'opens for a product with no price, offering to add one', :aggregate_failures do
      get better_together.billing_product_path(product, locale:)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('new-billing-price-btn')
    end

    it 'opens for a product that has a price' do
      create(:better_together_billing_price, product:, amount_cents: 750, currency: 'USD')

      get better_together.billing_product_path(product, locale:)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "a plan's price" do
    it 'is paid only by the ways the plan accepts' do
      expect(plan.current_price.payment_methods).to eq(%w[cash])
    end

    it 'leaves a one-off product payable by any way the platform settles itself' do
      price = create(:better_together_billing_price, product:, amount_cents: 750, currency: 'USD')

      expect(price.payment_methods).to include('cash', 'cheque')
    end
  end

  it 'keeps plans off the one-off Products page', :aggregate_failures do
    plan
    product

    get better_together.billing_products_path(locale:)

    expect(response.body).to include(ActionView::RecordIdentifier.dom_id(product))
    expect(response.body).not_to include(ActionView::RecordIdentifier.dom_id(plan))
  end

  describe 'the sale in person' do
    before { purchase_agreements_for(host_platform) }

    it 'lists each plan once', :aggregate_failures do
      plan

      get better_together.new_billing_walk_up_sale_path(locale:)

      values = Nokogiri::HTML(response.body).css('#billing-walk-up-plan option').map { |option| option['value'] }
      expect(values).to include(plan.id)
      expect(values).not_to include(plan.current_price.id)
    end

    it 'starts on a way of paying, not on a blank choice' do
      plan

      get better_together.new_billing_walk_up_sale_path(locale:)

      expect(Nokogiri::HTML(response.body).at_css('#billing-walk-up-method option[selected]')&.[]('value')).to eq('cash')
    end

    it "uses the picked buyer's own email when none is typed", :aggregate_failures do
      price = create(:better_together_billing_price, product:, amount_cents: 750, currency: 'USD')
      viewer = BetterTogether::Role.find_by!(identifier: 'platform_analytics_viewer')
      BetterTogether::PersonPlatformMembership.find_or_create_by!(member: buyer, joinable: host_platform, role: viewer) do |membership|
        membership.status = 'active'
      end

      post better_together.billing_walk_up_sale_path(locale:),
           params: { plan_id: price.id, payment_method: 'cash', buyer_id: buyer.id, buyer_email: '', agreements_accepted: '1' }

      order = BetterTogether::Billing::Order.order(:created_at).last
      expect(order&.buyer_email).to eq(buyer_user.email.downcase)
    end

    it 'still asks for an email for a buyer who is not on the platform' do
      post better_together.billing_walk_up_sale_path(locale:),
           params: { plan_id: plan.id, payment_method: 'cash', buyer_name: 'Pat Doe', buyer_email: '', agreements_accepted: '1' }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
