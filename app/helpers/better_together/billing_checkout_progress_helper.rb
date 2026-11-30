# frozen_string_literal: true

module BetterTogether
  # The progress bar for buying: which steps a buyer goes through and where they are on them.
  module BillingCheckoutProgressHelper
    # The steps of buying, in the order the buyer meets them. This is the one place the order is written down.
    # A free order has nothing to pay and no billing address; the last two steps are on the order page.
    def billing_checkout_steps(free: false, offline: false)
      keys = free ? %i[review agreements] : %i[review address method agreements]
      [*keys, :pay, :done].map do |key|
        label_key = key == :pay && offline ? 'pay_offline' : key
        { key:, label: t("better_together.billing.checkout.progress.step_#{label_key}") }
      end
    end

    # The progress bar for a checkout screen or the order page: `current` is one of the keys above.
    def billing_checkout_progress(current:, free: false, offline: false)
      step_progress(steps: billing_checkout_steps(free:, offline:), current:, id: 'billing-checkout-progress',
                    nav_label: t('better_together.billing.checkout.progress.nav_label'))
    end

    # Where an order is on the way through checkout: nil once it can no longer be paid (cancelled, expired).
    def billing_order_progress_step(order)
      return :pay if order.open?

      :done if %w[paid partially_refunded refunded].include?(order.status)
    end
  end
end
