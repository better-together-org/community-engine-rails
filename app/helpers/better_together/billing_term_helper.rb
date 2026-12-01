# frozen_string_literal: true

module BetterTogether
  # Words for a term that ends on a calendar date: what a catalog card, checkout and the subscription pages say about it.
  # The date is the platform's, in its time zone; a buyer elsewhere is told which zone.
  module BillingTermHelper
    FEATURE_KEY = 'billing_fixed_date_terms'

    # The price behind an item (a plan is read through the price it is sold at), only when its term ends on a date.
    def billing_fixed_date_price(item)
      price = item.is_a?(BetterTogether::Billing::Price) ? item : item.try(:current_price)
      price if price&.fixed_date?
    end

    # Whether the platform has the date-based term fields switched on for the person looking.
    def billing_fixed_date_terms_enabled?(platform)
      BetterTogether::FeatureGate.enabled?(FEATURE_KEY, actor: current_person, platform:)
    rescue KeyError
      false
    end

    # "Ends August 31, 2027", "Renews every year on August 31", or why a season is no longer for sale.
    def billing_term_text(price, now: Time.current)
      ends_on = price.term_ends_on
      return t('better_together.billing.fixed_terms.renews_every', day: billing_term_day(ends_on)) if price.repeating_fixed_date?
      return t('better_together.billing.fixed_terms.ended_on', date: l(ends_on, format: :long)) if now >= price.term_end.end_instant(ends_on)
      return t('better_together.billing.fixed_terms.closed', days: price.min_days_left) if price.sale_closed?(now:)

      t('better_together.billing.fixed_terms.ends_on', date: l(ends_on, format: :long))
    end

    # What a buyer who joins now pays and why, or nothing when it is the full price on a plain term.
    def billing_first_term_text(price, now: Time.current)
      return if price.sale_closed?(now:) || price.rollover_offered?(now:)

      amount = price.first_term_amount_cents(now:)
      full = billing_amount(price.amount_cents, price.currency)
      return t('better_together.billing.fixed_terms.first_term_full', amount: full) if amount == price.amount_cents

      t('better_together.billing.fixed_terms.first_term_share', amount: billing_amount(amount, price.currency), full:)
    end

    # "With 92 days or fewer left, joining also covers the next full term, through December 31, 2027." Nothing unless a roll-over is offered now.
    def billing_rollover_note(price, now: Time.current)
      return unless price.rollover_offered?(now:)

      date = l(billing_rollover_end(price, rolled: true, now:), format: :long)
      t('better_together.billing.fixed_terms.rollover_note', days: price.min_days_left, date:)
    end

    # The label of one roll-over choice at checkout: where the membership runs to, and what it costs.
    def billing_rollover_option(price, rolled:, now: Time.current)
      key = rolled ? 'option_rolled' : 'option_short'
      date = l(billing_rollover_end(price, rolled:, now:), format: :long)
      amount = billing_amount(price.first_term_amount_cents(now:, rolled:), price.currency)
      t("better_together.billing.fixed_terms.rollover.#{key}", date:, amount:)
    end

    # The last day of the first term for a buyer who took, or declined, the roll-over.
    def billing_rollover_end(price, rolled:, now: Time.current) = price.term_end.first_end_date(now, rolled:)

    def billing_term_zone_text(price)
      t('better_together.billing.fixed_terms.zone_note', zone: price.platform&.time_zone.presence || 'UTC')
    end

    # "August 31": the month and day a yearly term always ends on.
    def billing_term_day(date) = l(date, format: t('better_together.billing.fixed_terms.day_format'))
  end
end
