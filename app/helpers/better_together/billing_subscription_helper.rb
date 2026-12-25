# frozen_string_literal: true

module BetterTogether
  # View helpers for subscriptions Community Engine renews.
  module BillingSubscriptionHelper
    SUBSCRIPTION_BADGES = {
      'active' => 'bg-success', 'past_due' => 'bg-warning text-dark', 'unpaid' => 'bg-danger', 'canceled' => 'bg-secondary',
      'ending' => 'bg-info text-dark'
    }.freeze
    PERIOD_BADGES = {
      'pending' => 'bg-warning text-dark', 'needs_agreement' => 'bg-info text-dark', 'blocked' => 'bg-danger', 'paid' => 'bg-success',
      'waived' => 'bg-success', 'lapsed' => 'bg-dark'
    }.freeze

    # The subscription's state in words people use: running, ending (cancelled at the end of the period), past due, lapsed, ended.
    def billing_subscription_state(subscription)
      return 'ending' if subscription.status == 'active' && subscription.ends_at.present?

      subscription.status
    end

    def billing_subscription_status_badge(subscription)
      state = billing_subscription_state(subscription)
      tag.span(t("better_together.billing.subscriptions.state_#{state}", default: state.humanize),
               class: "badge #{SUBSCRIPTION_BADGES.fetch(state, 'bg-secondary')} subscription-status-badge")
    end

    # The day the subscription is paid up to. A vendor moves the period on when it raises the renewal, paid or not.
    def billing_paid_through(term)
      subscription = term.pay_subscription
      # Once unpaid, the vendor has moved the period on past renewals nobody paid, so no date can be trusted.
      return if subscription.status == 'unpaid' && !term.local?

      return subscription.current_period_end if term.local? || !billing_renewal_unpaid?(subscription)

      subscription.current_period_start || subscription.current_period_end
    end

    def billing_renewal_unpaid?(subscription) = %w[past_due unpaid].include?(subscription.status)

    def billing_period_status_badge(period)
      tag.span(t("better_together.billing.subscriptions.period_#{period.status}"),
               class: "badge #{PERIOD_BADGES.fetch(period.status, 'bg-secondary')} period-status-badge")
    end

    def billing_period_range(period)
      "#{l(period.starts_at.to_date, format: :long)} – #{l(period.ends_at.to_date, format: :long)}"
    end

    # Cancel and resume are for a subscription that is running; a lapsed or ended one is paid for again instead.
    def billing_subscription_cancelable?(subscription) = subscription.status == 'active' && subscription.ends_at.blank?

    # When a subscription stops: on the date it was set to end, or "until you cancel" for one that just keeps renewing.
    def billing_subscription_continuation(subscription, term: nil)
      return if term&.price&.fixed_date?

      if billing_subscription_resumable?(subscription)
        t('better_together.billing.subscriptions.ends_on', date: billing_time_text(subscription.ends_at, date_only: true))
      elsif billing_subscription_cancelable?(subscription)
        t('better_together.billing.subscriptions.until_cancelled')
      end
    end

    # A one-time season has its end set when it starts, so there is nothing to take back: pass its `term` to rule resume out.
    def billing_subscription_resumable?(subscription, term: nil)
      return false if term&.price&.one_time_season?

      subscription.status == 'active' && subscription.ends_at.present? && subscription.ends_at > Time.current
    end
  end
end
