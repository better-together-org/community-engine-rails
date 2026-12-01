# frozen_string_literal: true

require 'rails_helper'

# A buyer of a term that does not renew is told a week and a day before it ends, once each.
RSpec.describe BetterTogether::Billing::RemindSeasonEndsJob do
  include_context 'with subscription fixtures'

  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                          amount_cents: 3000, currency: 'USD', accepted_payment_methods: %w[cash store_credit], grace_days: 7)
  end
  let(:season) do
    travel_to(Time.utc(2027, 1, 15)) do
      create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                             term_ends_on: Date.new(2027, 8, 31), term_starts_on: Date.new(2027, 6, 1), term_repeats: false,
                                             amount_cents: 9200)
    end
  end
  let(:season_end) { Time.utc(2027, 9, 1) }

  before do
    season
    travel_to(Time.utc(2027, 7, 2, 15)) do
      order = place_order(purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: season }])
      pay_manually(order)
      follow_up
    end
    clear_notices
  end

  it 'runs on the billing queue' do
    expect(described_class.new.queue_name).to include('billing')
  end

  it 'tells the buyer a week out and a day out, once each however often it runs' do
    deliver_now do
      travel_to(season_end - 6.days) { 2.times { described_class.perform_now } }
      travel_to(season_end - 23.hours) { described_class.perform_now }
    end

    expect(kinds_for(buyer).count('season_ending')).to eq(2)
  end

  it 'says nothing a month out' do
    deliver_now { travel_to(season_end - 30.days) { described_class.perform_now } }

    expect(kinds_for(buyer)).not_to include('season_ending')
  end

  it 'says nothing for a subscription that is not date-based' do
    plain = start_subscription(at: Time.utc(2027, 2, 1), payer: create(:better_together_person))
    clear_notices
    deliver_now { travel_to(plain.pay_subscription.current_period_end - 23.hours) { described_class.perform_now } }

    expect(kinds_for(plain.payer)).not_to include('season_ending')
  end
end
