# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # Whether a subscription may move to a plan, and why not (see ChangePlan).
      class PlanChangeCheck
        # The prices the subscription could move to, this plan's own other intervals first.
        def self.options(term)
          check = new(term)
          candidates(term).includes(:product).select { |price| check.refusal(price).nil? }
                          .sort_by { |price| [price.product_id == term.plan_id ? 0 : 1, price.amount_cents] }
        end

        def self.candidates(term)
          recurring = Price.active.where(kind: 'recurring')
          recurring.where(product_id: term.platform.billing_plans.sold_by_platform.active.listed.select(:id))
                   .or(recurring.where(product_id: term.plan_id)).where.not(id: term.price_id)
        end

        def initialize(term)
          @term = term
        end

        # Why a move to this price is not possible, or nil. A move now must keep the interval; from the next period only a move to
        # another interval of the plan the subscriber is already on may change it.
        def refusal(price, now: false) # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
          return :not_running unless running?
          return :same_price if price.id == term.price_id
          return :not_available unless offered?(price)
          return :next_period_only if now && !term.local?
          return :fixed_date_term if now && term.price.fixed_date?
          return :different_term_end unless term.price.same_term_end_as?(price)
          return :different_schedule unless same_schedule?(price, now:)

          payment = payment_refusal(price)
          return payment if payment

          :over_limit if price.product_id != term.plan_id && over_limit?(price.product)
        end

        private

        attr_reader :term

        def running?
          term.pay_subscription.status == 'active' && term.pay_subscription.ends_at.blank? && (term.local? || processor_change.available?)
        end

        def processor_change = @processor_change ||= ProcessorPriceChange.new(term)

        # A processor has to hold the new price; a payment the seller confirms has to be one the new plan accepts.
        def payment_refusal(price)
          return (:not_available unless processor_change.bills?(price)) unless term.local?

          :method_not_accepted if Billing.manual_method?(term.payment_method) && price.payment_methods.exclude?(term.payment_method)
        end

        def offered?(price)
          plan = price.product
          plan.is_a?(Plan) && plan_offered?(plan) && price.recurring? && price.active? && !price.archived? && !price.free?
        end

        def plan_offered?(plan)
          plan.platform_id == term.platform_id && plan.seller_id.blank? && plan.active? && (plan.listed? || plan.id == term.plan_id)
        end

        def same_schedule?(price, now:)
          return false unless price.currency == term.currency

          # A processor keeps its billing date only when the interval stays the same.
          return true if !now && own_plan_here?(price)

          price.interval == term.price.interval && price.interval_count == term.price.interval_count
        end

        def own_plan_here?(price) = term.local? && price.product_id == term.plan_id

        def over_limit?(plan)
          owner = term.beneficiary_or_payer
          now = allowances(term.plan)
          later = allowances(plan)
          now.keys.union(later.keys).any? { |type| exceeds?(Entitlements::Meter.for(owner:, type:), now[type].to_i, later[type].to_i) }
        end

        def exceeds?(reading, old_amount, new_amount)
          !reading.unlimited? && reading.used > reading.limit - old_amount + new_amount
        end

        def allowances(plan)
          grants = plan.grants.where(kind: 'quota_allowance')
          grants.to_h { |grant| [grant.parameters['quota_type'].to_s, Integer(grant.parameters['amount'], exception: false).to_i] }
        end
      end
    end
  end
end
