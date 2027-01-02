# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::BillingCheckoutProgressHelper do
  before { helper.extend(BetterTogether::StepProgressHelper) }

  describe '#billing_checkout_steps' do
    let(:keys) { ->(**options) { helper.billing_checkout_steps(**options).pluck(:key) } }

    it 'lists the steps in the order the buyer meets them' do
      expect(keys.call).to eq(%i[review address method agreements pay done])
    end

    it 'drops the billing address and payment method for a free order' do
      expect(keys.call(free: true)).to eq(%i[review agreements pay done])
    end

    it 'words the pay step as sending a payment for an offline method' do
      expect(helper.billing_checkout_steps(offline: true).find { |step| step[:key] == :pay }[:label]).to eq('Send payment')
    end
  end

  describe '#billing_checkout_progress' do
    it 'renders the bar with the current step marked and earlier ones done' do
      page = Capybara.string(helper.billing_checkout_progress(current: :method))

      expect(page).to have_css('nav#billing-checkout-progress[aria-label="Checkout steps"]')
      expect(page).to have_css('li#step-progress-method[aria-current="step"]', text: 'Payment method')
      expect(page).to have_css('li#step-progress-address.step-progress-done')
    end
  end

  describe '#billing_order_progress_step' do
    let(:step_for) { ->(status) { helper.billing_order_progress_step(build_stubbed(:better_together_billing_order, status:)) } }

    it 'is pay while the order waits for payment' do
      expect(step_for.call('awaiting_payment')).to eq(:pay)
      expect(step_for.call('partially_paid')).to eq(:pay)
    end

    it 'is done once paid' do
      expect(step_for.call('paid')).to eq(:done)
    end

    it 'is nothing once the order can no longer be paid' do
      expect(step_for.call('cancelled')).to be_nil
      expect(step_for.call('expired')).to be_nil
    end
  end
end
