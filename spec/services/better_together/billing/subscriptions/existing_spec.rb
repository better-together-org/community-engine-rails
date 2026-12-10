# frozen_string_literal: true

require 'rails_helper'

# A person keeps one subscription per plan.
RSpec.describe BetterTogether::Billing::Subscriptions::Existing do
  include_context 'with subscription fixtures'

  def find_existing(person: buyer) = described_class.call(platform: host_platform, person:, plan: sub_plan)

  def subscribe_again(**attrs)
    place_order(buyer:, purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: sub_plan }], **attrs)
  end

  it 'finds nothing for a person with no subscription or order' do
    expect(find_existing).to be_nil
  end

  it 'finds the running subscription, and only for its own person' do
    term = start_subscription

    expect(find_existing).to eq(term)
    expect(find_existing(person: other_buyer)).to be_nil
  end

  it 'finds an order for the plan that is still waiting for payment' do
    order = subscribe_again

    expect(find_existing).to eq(order)
  end

  it 'finds nothing once the subscription has ended' do
    term = start_subscription
    term.pay_subscription.update_columns(status: 'canceled', ends_at: 1.day.ago) # rubocop:disable Rails/SkipsModelValidations

    expect(find_existing).to be_nil
  end

  it 'refuses a second subscription to the plan when placing, naming the one held' do
    term = start_subscription

    expect { subscribe_again }.to raise_error(BetterTogether::Billing::Orders::Place::AlreadySubscribed) { |error|
      expect(error.existing).to eq(term)
    }
  end

  it 'refuses a second order while the first waits for payment, and leaves only the first' do
    first = subscribe_again

    expect { subscribe_again }.to raise_error(BetterTogether::Billing::Orders::Place::AlreadySubscribed)
    expect(host_platform.billing_orders.bought_by(buyer).to_a).to eq([first])
  end

  it 'still finds an order that is paid but whose subscription has not started yet' do
    order = subscribe_again
    order.update_columns(status: 'paid') # rubocop:disable Rails/SkipsModelValidations

    expect(find_existing).to eq(order)
  end

  it 'still finds an expired hold, because a late payment can start the subscription' do
    order = subscribe_again
    order.update_columns(status: 'expired') # rubocop:disable Rails/SkipsModelValidations

    expect(find_existing).to eq(order)
  end

  it 'finds a gift order for the person it names, and not for the payer' do
    order = subscribe_again(buyer: other_buyer, on_behalf_of: buyer)

    expect(find_existing).to eq(order)
    expect(find_existing(person: other_buyer)).to be_nil
  end

  it 'lets someone else subscribe to the same plan, and the same person buy a different plan' do
    start_subscription
    other_plan = create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil,
                                                       billing_interval: 'month', amount_cents: 1000, currency: 'USD',
                                                       accepted_payment_methods: %w[cash])

    expect(subscribe_again(buyer: other_buyer)).to be_persisted
    expect(subscribe_again(line_items: [{ purchasable: other_plan }])).to be_persisted
  end
end
