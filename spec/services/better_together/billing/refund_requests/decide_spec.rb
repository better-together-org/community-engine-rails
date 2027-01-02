# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::RefundRequests::Decide do
  include_context 'with orders fixtures'
  include ActiveJob::TestHelper

  let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout refunds]) }
  let(:steward) { create(:better_together_person) }
  let(:order) { place_order }
  let!(:payment) do
    BetterTogether::Billing::Payments::Succeed.call(
      BetterTogether::Billing::Payments::Create.call(order:, processor: 'fake', amount_cents: order.total_cents, idempotency_key: 'req'),
      reference: 'ch_1'
    )
  end
  let(:request) do
    order.refund_requests.create!(platform_id: order.platform_id, requester: buyer, reason: 'other', currency: order.currency, status: 'pending')
  end

  it 'starts a pending refund at the processor for what is approved, and queues the send' do
    expect { described_class.call(request:, decider: steward, outcome: 'approve', approved_amount_cents: 1000) }
      .to have_enqueued_job(BetterTogether::Billing::DispatchRefundJob)

    expect(request.reload).to have_attributes(status: 'partially_approved', approved_amount_cents: 1000)
    expect(payment.refunds.first).to have_attributes(status: 'pending', amount_cents: 1000,
                                                     idempotency_key: "refund_request:#{request.id}:#{payment.id}")
  end

  it 'makes no refund when the processor can no longer make them' do
    request # asked while the processor could refund
    BetterTogether::Billing.register_processor(:fake, -> { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout]) })

    expect { described_class.call(request:, decider: steward, outcome: 'approve') }
      .to raise_error(described_class::Refused)
    expect(payment.refunds).to be_empty
  end
end
