# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::DispatchRefundJob do
  it 'sends the refund, given its id only' do
    refund = instance_double(BetterTogether::Billing::Refund)
    allow(BetterTogether::Billing::Refund).to receive(:find).with('r1').and_return(refund)
    allow(BetterTogether::Billing::Refunds::Dispatch).to receive(:call)

    described_class.perform_now('r1')

    expect(BetterTogether::Billing::Refunds::Dispatch).to have_received(:call).with(refund)
  end

  it 'is dropped when the refund is gone' do
    expect { described_class.perform_now(SecureRandom.uuid) }.not_to raise_error
  end
end
