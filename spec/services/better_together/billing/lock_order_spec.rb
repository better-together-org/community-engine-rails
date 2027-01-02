# frozen_string_literal: true

require 'rails_helper'

# Money paths lock the order before its payments (see DeadlockRetry), so a refund cannot cross a cancel or a settle.
RSpec.describe 'Billing lock order' do # rubocop:disable RSpec/DescribeClass
  include_context 'with orders fixtures'

  let(:order) { place_order }
  let(:payment) do
    BetterTogether::Billing::Payments::Succeed.call(
      BetterTogether::Billing::Payments::Create.call(order:, processor: 'fake', amount_cents: 4500, idempotency_key: 'req')
    )
  end

  # The tables whose rows were locked, in the order they were locked.
  def locked_tables(&)
    tables = []
    callback = lambda do |*, payload|
      match = payload[:sql].match(/FROM "(better_together_billing_(?:orders|payments))" .*FOR UPDATE/m)
      tables << match[1].delete_prefix('better_together_billing_') if match
    end
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record', &)
    tables.chunk_while { |a, b| a == b }.map(&:first)
  end

  it 'locks the order, then the payment, when recording a refund' do
    payment
    tables = locked_tables do
      BetterTogether::Billing::Refunds::Record.call(payment:, amount_cents: 1000, idempotency_key: 'refund-1')
    end

    expect(tables.first(2)).to eq(%w[orders payments])
  end

  it 'locks the order, then the payment, when resolving a refund' do
    refund = BetterTogether::Billing::Refunds::Record.call(payment:, amount_cents: 1000, idempotency_key: 'refund-2', status: 'pending')
    tables = locked_tables { BetterTogether::Billing::Refunds::Resolve.call(refund, status: 'succeeded') }

    expect(tables.first(2)).to eq(%w[orders payments])
  end

  it 'locks the order, then the payment, when cancelling an order' do
    open_order = place_order
    BetterTogether::Billing::Payments::Create.call(order: open_order, processor: 'fake', amount_cents: 4500, idempotency_key: 'pending')
    tables = locked_tables { BetterTogether::Billing::Orders::Cancel.call(open_order) }

    expect(tables.first(2)).to eq(%w[orders payments])
  end
end
