# frozen_string_literal: true

require 'rails_helper'

# A subscription a processor renews: each paid renewal becomes an order holding what was actually charged, and the
# tax the processor bills follows Community Engine's rates from the next invoice on.
RSpec.describe 'Renewals a processor charges', :skip_host_setup do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'
  include_context 'with processor subscriptions'
  include_context 'with quebec tax'

  before { BetterTogether::Billing.register_processor(:stripe, -> { BetterTogether::Billing::FakeAdapter.new(processor: :stripe) }) }

  # 30.00 USD: GST 5% is 1.50 and QST 9.975% is 2.99, so 34.49 in all.
  let(:term) { start_taxed_processor_subscription(quebec_address) }
  let(:gst) { host_platform.billing_tax_rates.order(:created_at).first }
  let(:qst) { host_platform.billing_tax_rates.order(:created_at).last }
  let(:actual) do
    [BetterTogether::Billing::ChargedTax.new(rate_ref: gst.id, amount_cents: 150),
     BetterTogether::Billing::ChargedTax.new(rate_ref: qst.id, amount_cents: 299)]
  end

  def record(amount_cents: 3449, taxes: actual, reference: 'in_1')
    BetterTogether::Billing::Subscriptions::RecordRenewal.call(term:, reference:, amount_cents:, taxes:, charge_reference: 'ch_1')
  end

  def mismatches = BetterTogether::Billing::NotificationReceipt.where(kind: 'payment_amount_mismatch')

  def report
    BetterTogether::Billing::TaxReport.new(platform: host_platform, from: 1.day.ago, to: 1.day.from_now).call.for_currency('USD')
  end

  it 'records a paid order with the tax as tax, which the tax report counts', :aggregate_failures do
    term
    before = report&.tax_collected_cents.to_i
    order = record

    expect(order).to have_attributes(status: 'paid', purpose: 'subscription', subject: term, total_cents: 3449, tax_cents: 449,
                                     review_reason: nil)
    expect(order.tax_lines.map(&:amount_cents)).to contain_exactly(150, 299)
    expect(order.payments.sole).to have_attributes(processor: 'stripe', amount_cents: 3449, processor_reference: 'ch_1', status: 'succeeded')
    expect(report.tax_collected_cents - before).to eq(449)
  end

  it 'records one order per invoice, however often it is told' do
    term

    first = nil
    expect { first = record }.to change { host_platform.billing_orders.where(subject: term).count }.by(1)
    expect { expect(record).to eq(first) }.not_to(change { host_platform.billing_orders.count })
  end

  it 'starts no periods and renews nothing itself' do
    perform_enqueued_jobs { record }

    expect(term.periods.reload).to be_empty
  end

  it 'records the renewal even when the terms changed since the payer accepted them' do
    term
    change_subscription_agreement

    expect(record).to be_paid
  end

  it 'can be refunded' do
    payment = record.payments.sole
    BetterTogether::Billing::Refunds::Record.call(payment:, amount_cents: 3449, idempotency_key: 'r1', status: 'succeeded')

    expect(payment.order.reload.status).to eq('refunded')
  end

  { 'undercharge' => [3000, []], 'overcharge' => [3600, nil] }.each do |name, (amount, taxes)|
    it "records an #{name} as charged, keeps it in the report and marks it for review", :aggregate_failures do
      term
      before = report&.tax_collected_cents.to_i
      order = record(amount_cents: amount, taxes: taxes || actual)

      expect(order).to have_attributes(status: 'paid', total_cents: amount, tax_cents: (taxes || actual).sum(&:amount_cents),
                                       review_reason: 'charge_mismatch', calculated_total_cents: 3449, calculated_tax_cents: 449)
      expect(report.tax_collected_cents - before).to eq(order.tax_cents)
      expect(mismatches).to be_present
    end
  end

  it 'records a first payment that differs from the order the same way' do
    order = place_order(buyer:, purpose: 'one_time', tax_address: quebec_address, line_items: [{ purchasable: sub_plan }])
    payment = BetterTogether::Billing::Payments::Create.call(order:, processor: 'stripe', amount_cents: order.total_cents,
                                                             idempotency_key: 'first')

    BetterTogether::Billing::Payments::Succeed.call(payment, reference: 'ch_2', amount_cents: 3000, taxes: [])

    expect(order.reload).to have_attributes(status: 'paid', total_cents: 3000, tax_cents: 0, review_reason: 'charge_mismatch',
                                            calculated_total_cents: 3449)
  end

  describe 'bringing a subscription up to date' do
    let(:stripe_adapter) { BetterTogether::Billing::FakeAdapter.new(processor: :stripe, capabilities: %i[subscription_tax]) }
    let(:sync) { BetterTogether::Billing::Subscriptions::SyncTaxes }

    before do
      allow(BetterTogether::Billing).to receive(:processor_adapter).and_call_original
      allow(BetterTogether::Billing).to receive(:processor_adapter).with('stripe').and_return(stripe_adapter)
      allow(BetterTogether::Billing::Configuration).to receive(:context_for).and_return(:context)
      allow(stripe_adapter).to receive(:sync_subscription_taxes).and_return(true)
      term
    end

    it 'only looks unless told to apply', :aggregate_failures do
      expect(sync.call(platform: host_platform).map(&:changed)).to eq([true])
      expect(stripe_adapter).to have_received(:sync_subscription_taxes)
        .with(hash_including(dry_run: true, subscription_reference: term.pay_subscription.processor_id))
    end

    it 'sends the rates when applying' do
      sync.call(platform: host_platform, apply: true)

      expect(stripe_adapter).to have_received(:sync_subscription_taxes).with(hash_including(dry_run: false))
    end

    it 'reports a subscription the processor refuses and carries on' do
      allow(stripe_adapter).to receive(:sync_subscription_taxes).and_raise(BetterTogether::Billing::ProcessorAdapter::LookupError)

      expect(sync.call(platform: host_platform, apply: true).sole.error).to be_present
    end
  end

  describe 'the tax the processor should bill from the next invoice' do
    let(:billed) { BetterTogether::Billing::Subscriptions::TaxNow.call(term: term.reload) }

    it 'lists each rate with its jurisdiction and whether the price holds it' do
      expect(billed.map { |tax| [tax.ref, tax.rate.to_s('F'), tax.inclusive, tax.country_iso, tax.region_code] })
        .to contain_exactly([gst.id, '0.05', false, 'CA', nil], [qst.id, '0.09975', false, 'CA', 'QC'])
    end

    it 'follows a rate that changes, as in force on the next billing date' do
      term
      qst.update!(rate: 0.1)

      expect(billed.map { |tax| tax.rate.to_s('F') }).to contain_exactly('0.05', '0.1')
    end

    it 'includes a rate that starts before the next invoice' do
      term
      qst.update!(starts_at: 1.week.from_now)

      expect(billed.map(&:ref)).to include(qst.id)
    end

    it 'is looked at again when a rate changes' do
      term

      expect { qst.update!(rate: 0.1) }
        .to have_enqueued_job(BetterTogether::Billing::SyncSubscriptionTaxesJob).with(host_platform.id)
    end
  end
end
