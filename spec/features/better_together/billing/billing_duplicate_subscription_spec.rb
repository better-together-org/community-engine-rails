# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as a buyer who already holds a plan: asking for it again goes to the subscription they have, or to the
# order that is waiting for payment, and no second one is made.
RSpec.describe 'Billing duplicate subscription', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  before { Current.platform = host_platform }

  after { Current.platform = nil }

  def alert_text(key) = I18n.t("better_together.billing.checkout.#{key}", plan: monthly_plan.name)

  it 'sends a buyer who holds the plan to their subscription (B12)', :aggregate_failures do
    activate_subscription
    visit(checkout_path(monthly_plan, 'cash'))

    expect(page).to have_current_path(%r{/billing/subscriptions/}, wait: 10)
    expect(page).to have_css('.alert', text: alert_text('already_subscribed'))
    expect(BetterTogether::Billing::SubscriptionTerm.count).to eq(1)
    expect_axe_clean
  end

  it 'sends a buyer with an unpaid order to that order, not a second one (B12)', :aggregate_failures do
    capybara_login_as_user
    order = place_checkout('cash', target: monthly_plan)
    visit(checkout_path(monthly_plan, 'cash'))

    expect(page).to have_current_path(%r{/billing/orders/#{order.id}}, wait: 10)
    expect(page).to have_css('.alert', text: alert_text('already_ordered'))
    expect(host_platform.billing_orders.where(buyer: buyer).count).to eq(1)
  end
end
