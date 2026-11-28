# frozen_string_literal: true

require 'rails_helper'

# A payer moves a subscription to another plan from the next period.
RSpec.describe 'Billing subscription plan change', type: :request do # rubocop:disable RSpec/DescribeClass, RSpecRails/InferredSpecType
  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:term) { start_subscription }
  let!(:bigger) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                          amount_cents: 5000, currency: 'USD', accepted_payment_methods: %w[cash store_credit], listed: true)
  end
  let(:service) { BetterTogether::Billing::Subscriptions::ChangePlan }

  def change_path = better_together.change_plan_billing_subscription_path(term, locale:)

  before do
    term
    sign_in buyer_user
  end

  it 'offers the prices of the other plans' do
    get better_together.billing_subscription_path(term, locale:)

    expect(response.body).to include('subscription-plan-change-select', bigger.current_price.id)
  end

  it 'saves the choice and changes nothing until the next period' do
    post change_path, params: { plan_id: bigger.id }

    expect(term.reload).to have_attributes(pending_plan: bigger, plan: sub_plan, unit_amount_cents: 3000)
  end

  it 'withdraws the choice' do
    post change_path, params: { plan_id: bigger.id }

    delete change_path

    expect(term.reload.pending_plan).to be_nil
  end

  it 'moves to the new plan and price when the next period is made' do
    service.request(term:, plan: bigger)

    generate_renewal(term, at: start_time + 20.days)

    expect(term.reload).to have_attributes(plan: bigger, unit_amount_cents: 5000, pending_plan: nil)
    expect(term.periods.last.order.total_cents).to be >= 5000
  end

  it 'refuses a move now to a price on another schedule' do
    yearly = create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'year',
                                                   amount_cents: 30_000, currency: 'USD', accepted_payment_methods: %w[cash], listed: true)

    expect { service.now(term:, plan: yearly) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:different_schedule) }
  end

  it 'refuses a move from the next period to another plan on a different schedule' do
    yearly = create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'year',
                                                   amount_cents: 30_000, currency: 'USD', accepted_payment_methods: %w[cash], listed: true)

    expect { service.request(term:, plan: yearly) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:different_schedule) }
    expect(service.options(term).map(&:product_id)).not_to include(yearly.id)
  end

  it 'still moves a change that was requested before prices were recorded' do
    term.update!(pending_plan: bigger, pending_price: nil, pending_plan_requested_at: Time.current)

    generate_renewal(term, at: start_time + 20.days)

    expect(term.reload).to have_attributes(plan: bigger, unit_amount_cents: 5000, pending_plan: nil)
  end

  it 'refuses a price in another currency' do
    euro = create(:better_together_billing_price, product: sub_plan, platform: sub_plan.platform, kind: 'recurring', interval: 'month',
                                                  amount_cents: 3000, currency: 'EUR')

    expect { service.request(term:, price: euro) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:different_schedule) }
  end

  context 'when the same plan is also sold yearly' do
    let!(:annual) do
      create(:better_together_billing_price, product: sub_plan, platform: sub_plan.platform, kind: 'recurring', interval: 'year',
                                             amount_cents: 30_000, currency: 'USD')
    end

    it 'offers the other interval of the plan the subscriber is on' do
      get better_together.billing_subscription_path(term, locale:)

      expect(response.body).to include('subscription-plan-change-select', annual.id)
    end

    it 'saves the choice through the page and changes nothing until the next period' do
      post change_path, params: { price_id: annual.id }

      expect(term.reload).to have_attributes(pending_price: annual, unit_amount_cents: 3000)
    end

    it 'moves to the yearly price when the next period is made and counts years from there' do
      service.request(term:, price: annual)

      generate_renewal(term, at: start_time + 20.days)

      expect(term.reload).to have_attributes(price: annual, unit_amount_cents: 30_000, pending_price: nil, anchor_sequence: 1)
      expect(term.periods.last.ends_at).to be_within(2.days).of(term.periods.last.starts_at + 1.year)
    end

    it 'refuses the price it is already on' do
      expect { service.request(term:, price: term.price) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:same_price) }
    end

    it 'refuses to move to the yearly price now' do
      expect { service.now(term:, price: annual) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:different_schedule) }
    end
  end

  it 'refuses the plan it is already on' do
    expect { service.request(term:, plan: sub_plan) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:same_price) }
  end

  it 'turns another person away' do
    sign_in other_buyer_user

    post change_path, params: { plan_id: bigger.id }

    expect(term.reload.pending_plan).to be_nil
  end

  it 'does not let a stray update change the plan' do
    expect(term.update(plan: bigger)).to be(false)
  end

  context 'when it changes now' do
    let(:halfway) { start_time + 15.days }
    let!(:cheaper) do
      create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                            amount_cents: 1000, currency: 'USD', accepted_payment_methods: %w[cash store_credit], listed: true)
    end

    it 'prorates a more expensive plan by the days left' do
      travel_to(halfway) do
        expect(service.prorated_cents(term, bigger)).to be_within(100).of(1000)
      end
    end

    it 'invoices the difference for a more expensive plan and keeps the old plan until it is paid' do
      outcome = travel_to(halfway) { service.now(term:, plan: bigger) }

      expect(outcome).to have_attributes(mode: :invoiced, order: be_present)
      expect(term.reload).to have_attributes(plan: sub_plan, pending_plan: bigger, pending_plan_order: outcome.order)
    end

    it 'moves to the more expensive plan once that invoice is paid' do
      outcome = travel_to(halfway) { service.now(term:, plan: bigger) }

      travel_to(halfway) do
        pay_manually(outcome.order)
        follow_up
      end

      expect(term.reload).to have_attributes(plan: bigger, unit_amount_cents: 5000, pending_plan: nil, pending_plan_order: nil)
    end

    it 'moves to a cheaper plan at once and gives the difference back as store credit' do
      travel_to(halfway) { service.now(term:, plan: cheaper) }

      expect(term.reload.plan).to eq(cheaper)
      expect(credit.usable_cents(platform: host_platform, holder: buyer, currency: 'USD')).to be_positive
    end

    it 'cancels the invoice when the change is withdrawn' do
      outcome = travel_to(halfway) { service.now(term:, plan: bigger) }

      service.withdraw(term: term.reload)

      expect([term.reload.pending_plan, outcome.order.reload.status]).to eq([nil, 'cancelled'])
    end

    it 'changes at once through the page when asked to' do
      travel_to(halfway) { post change_path, params: { plan_id: cheaper.id, when: 'now' } }

      expect(term.reload.plan).to eq(cheaper)
    end
  end
end
