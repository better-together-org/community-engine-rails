# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Refunds::Issue do
  include_context 'with orders fixtures'
  include ActiveJob::TestHelper

  let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout refunds]) }
  let(:order) { place_order }
  let(:payment) do
    BetterTogether::Billing::Payments::Succeed.call(
      BetterTogether::Billing::Payments::Create.call(order:, processor: 'fake', amount_cents: 4500, idempotency_key: 'req'),
      reference: 'ch_1'
    )
  end

  def issue(**attrs) = described_class.call(payment:, amount_cents: 1000, idempotency_key: 'refund-1', reason: 'requested_by_buyer', **attrs)

  it 'records a pending refund under its own key before the processor is asked, and queues the send' do
    refund = nil
    expect { refund = issue }.to have_enqueued_job(BetterTogether::Billing::DispatchRefundJob)

    expect(refund).to have_attributes(status: 'pending', amount_cents: 1000, idempotency_key: 'refund-1', processor_reference: nil)
    expect(adapter.calls.map(&:first)).not_to include(:refund)
    expect(payment.reload).to be_partially_refunded
  end

  it 'returns the refund already started when the request is repeated' do
    first = issue

    expect { expect(issue).to eq(first) }.not_to change(BetterTogether::Billing::Refund, :count)
  end

  it 'refuses a payment whose processor cannot make refunds' do
    adapter = BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout])
    BetterTogether::Billing.register_processor(:fake, -> { adapter })

    expect { issue }.to raise_error(described_class::Refused)
  end

  it 'refuses more than is left to refund' do
    expect { issue(amount_cents: 5000) }.to raise_error(described_class::Refused, /refunded/)
  end
end
