# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::Refunds::Resolve do
  include_context 'with orders fixtures'

  let(:order) { place_order }
  let(:payment) do
    BetterTogether::Billing::Payments::Succeed.call(
      BetterTogether::Billing::Payments::Create.call(order:, processor: 'fake', amount_cents: 4500, idempotency_key: 'req'),
      reference: 'ch_1'
    )
  end
  let(:refund) do
    BetterTogether::Billing::Refunds::Record.call(payment:, amount_cents: 1000, idempotency_key: 'refund-1', status: 'pending', notify: false)
  end

  it 'settles a pending refund as refunded' do
    described_class.call(refund, status: 'succeeded')

    expect(refund.reload.status).to eq('succeeded')
    expect(payment.reload).to be_partially_refunded
  end

  %w[failed voided].each do |status|
    it "un-refunds the payment and tells operators when the refund is #{status}" do
      refund
      allow(BetterTogether::Billing::Notifications).to receive(:deliver)

      described_class.call(refund, status:)

      expect(refund.reload.status).to eq(status)
      expect(refund).not_to be_counted
      expect(payment.reload).to be_succeeded
      expect(BetterTogether::Billing::Notifications).to have_received(:deliver)
        .with('refund_failed', subject: refund, dedupe_key: "refund-#{status}:#{refund.id}")
    end
  end

  it 'leaves a refund that is already resolved as it is' do
    described_class.call(refund, status: 'voided')

    expect { described_class.call(refund, status: 'succeeded') }.not_to(change { refund.reload.status })
  end

  it 'refuses a result it does not know' do
    expect { described_class.call(refund, status: 'pending') }.to raise_error(described_class::Refused)
  end
end
