# frozen_string_literal: true

# A subscription a payment processor renews (a `Pay::Stripe::Subscription`), adopted from the order that bought it, as a
# processor extension does it. Include 'with subscription fixtures' first. Core has no Stripe SDK, so specs stub Pay's calls.
RSpec.shared_context 'with processor subscriptions' do
  def start_processor_subscription(payer: buyer)
    customer = Pay::Stripe::Customer.create!(owner: payer, platform: host_platform, processor: 'stripe',
                                             processor_id: "cus_#{SecureRandom.hex(6)}")
    subscription = Pay::Stripe::Subscription.create!(customer:, name: 'default', processor_id: "sub_#{SecureRandom.hex(6)}",
                                                     processor_plan: 'price_1', status: 'active',
                                                     current_period_start: Time.current, current_period_end: 1.month.from_now)
    order = place_order(buyer: payer, purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: sub_plan }])
    BetterTogether::Billing::Subscriptions::Adopt.call(pay_subscription: subscription, order:)
  end

  # The same, bought from a place that is taxed.
  def start_taxed_processor_subscription(address)
    customer = Pay::Stripe::Customer.create!(owner: buyer, platform: host_platform, processor: 'stripe',
                                             processor_id: "cus_#{SecureRandom.hex(6)}")
    subscription = Pay::Stripe::Subscription.create!(customer:, name: 'default', processor_id: "sub_#{SecureRandom.hex(6)}",
                                                     processor_plan: 'price_1', status: 'active',
                                                     current_period_start: Time.current, current_period_end: 1.month.from_now)
    order = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: address,
                        line_items: [{ purchasable: sub_plan }])
    BetterTogether::Billing::Subscriptions::Adopt.call(pay_subscription: subscription, order:)
  end
end
