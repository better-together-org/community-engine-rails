# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Refunds::Dispatch do
  include_context 'with orders fixtures'

  let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout refunds]) }
  let(:order) { place_order }
  let(:payment) do
    BetterTogether::Billing::Payments::Succeed.call(
      BetterTogether::Billing::Payments::Create.call(order:, processor: 'fake', amount_cents: 4500, idempotency_key: 'req'),
      reference: 'ch_1'
    )
  end
  let(:refund) do
    BetterTogether::Billing::Refunds::Record.call(payment:, amount_cents: 1000, idempotency_key: 'refund-1', status: 'pending',
                                                  reason: 'requested_by_buyer', notify: false)
  end

  it 'sends the refund with its own key and the payment reference, keeps the reference and settles a finished refund' do
    described_class.call(refund)

    sent = adapter.calls.find { |call| call.first == :refund }.last
    expect(sent).to include(payment_reference: 'ch_1', amount_cents: 1000, idempotency_key: 'refund-1', reason: 'requested_by_buyer')
    expect(refund.reload).to have_attributes(status: 'succeeded', processor_reference: 're_refund-1')
  end

  def result(status) = BetterTogether::Billing::RefundResult.new(reference: 're_9', status:, amount_cents: 1000)

  it 'keeps only the reference when the processor has not finished' do
    allow(adapter).to receive(:refund).and_return(result('pending'))

    described_class.call(refund)

    expect(refund.reload).to have_attributes(status: 'pending', processor_reference: 're_9')
  end

  it 'un-refunds when the processor says it failed' do
    allow(adapter).to receive(:refund).and_return(result('failed'))

    described_class.call(refund)

    expect(refund.reload.status).to eq('failed')
    expect(payment.reload).to be_succeeded
  end

  it 'does not send a refund twice' do
    described_class.call(refund)

    expect { described_class.call(refund) }.not_to(change { adapter.calls.count { |call| call.first == :refund } })
  end

  it 'leaves the refund pending when the call raises, so the job can retry with the same key' do
    allow(adapter).to receive(:refund).and_raise(StandardError, 'timeout')

    expect { described_class.call(refund) }.to raise_error(StandardError, 'timeout')
    expect(refund.reload).to have_attributes(status: 'pending', processor_reference: nil)
  end
end
