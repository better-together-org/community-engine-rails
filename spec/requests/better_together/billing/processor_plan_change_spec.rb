# frozen_string_literal: true

require 'rails_helper'

# A payer moves a subscription a processor renews to another price, from the next period.
RSpec.describe 'Billing plan change for a processor-renewed subscription' do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with processor subscriptions'
  include_context 'with card plan change'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let(:service) { BetterTogether::Billing::Subscriptions::ChangePlan }

  def renew(amount_cents, price_reference)
    BetterTogether::Billing::Subscriptions::RecordRenewal.call(term: term.reload, reference: 'in_2', amount_cents:,
                                                               price_references: [price_reference])
  end

  def change_path = better_together.change_plan_billing_subscription_path(term, locale:)

  before { sign_in buyer_user }

  it 'offers the other plan, from the next period only', :aggregate_failures do
    get better_together.billing_subscription_path(term, locale:)

    expect(response.body).to include('subscription-plan-change-select', 'subscription-plan-change-next-only')
    expect(response.body).not_to include('prorated', 'subscription-plan-change-when-now', 'subscription-method-change')
  end

  it 'tells the processor the new price and keeps the current plan until it is paid for', :aggregate_failures do
    post change_path, params: { price_id: bigger.current_price.id, when: 'next' }

    expect(card_adapter).to have_received(:change_subscription_price).with(hash_including(from_reference: 'price_1', to_reference: 'price_2'))
    expect(term.reload).to have_attributes(plan: sub_plan, pending_plan: bigger)
  end

  it 'puts the old price back when withdrawn', :aggregate_failures do
    service.request(term:, price: bigger.current_price)

    delete change_path

    expect(card_adapter).to have_received(:change_subscription_price).with(hash_including(from_reference: 'price_2', to_reference: 'price_1'))
    expect(term.reload.pending_plan).to be_nil
  end

  it 'saves nothing when the processor refuses', :aggregate_failures do
    allow(card_adapter).to receive(:change_subscription_price).and_raise(StandardError)

    post change_path, params: { price_id: bigger.current_price.id, when: 'next' }

    expect(term.reload.pending_plan).to be_nil
    expect(flash[:alert]).to be_present
  end

  it 'keeps the waiting change and says so when the processor will not put the old price back', :aggregate_failures do
    service.request(term:, price: bigger.current_price)
    allow(card_adapter).to receive(:change_subscription_price).and_raise(StandardError)

    delete change_path

    expect(response).to redirect_to(better_together.billing_subscription_path(term, locale:))
    expect(flash[:alert]).to be_present
    expect(term.reload.pending_plan).to eq(bigger)
  end

  it 'refuses a move now' do
    expect { service.now(term:, price: bigger.current_price) }.to raise_error(service::Refused) { |e| expect(e.code).to eq(:next_period_only) }
  end

  it 'changes the plan when a renewal at the new price is paid', :aggregate_failures do
    service.request(term:, price: bigger.current_price)

    renew(5000, 'price_2')

    expect(term.reload).to have_attributes(plan: bigger, unit_amount_cents: 5000, pending_plan: nil)
  end

  it 'leaves the plan alone when the renewal is still at the old price' do
    service.request(term:, price: bigger.current_price)

    renew(3000, 'price_1')

    expect(term.reload).to have_attributes(plan: sub_plan, pending_plan: bigger)
  end
end
