# frozen_string_literal: true

module BetterTogether
  module Billing
    module Subscriptions
      # The subscription a person already has to a plan, or the order that is about to start one. A person keeps one subscription
      # per plan: a second one would charge them twice for the same thing. Buying a subscription for someone else is not built yet,
      # so the person in question is the buyer, and a term counts when it is for them (as its beneficiary, or as its payer when
      # it names none).
      #
      #   Subscriptions::Existing.call(platform:, person:, plan:)  # => a SubscriptionTerm, an Order or nil
      class Existing
        LIVE_STATUSES = %w[trialing active past_due].freeze
        PENDING_STATUSES = (Order::OPEN_STATUSES + %w[expired paid]).freeze

        def self.call(...) = new(...).call

        def initialize(platform:, person:, plan:)
          @platform = platform
          @person = person
          @plan = plan
        end

        def call = term || open_order

        private

        attr_reader :platform, :person, :plan

        # A subscription that has not ended: running, in its trial or in its grace, and not already cancelled past today.
        def term
          live_terms.detect { |candidate| candidate.beneficiary_or_payer == person }
        end

        def live_terms
          not_ended = Pay::Subscription.where(ends_at: nil).or(Pay::Subscription.where(Pay::Subscription.arel_table[:ends_at].gt(Time.current)))
          platform.billing_subscription_terms.where(plan_id: plan.id).joins(:pay_subscription)
                  .where(pay_subscriptions: { status: LIVE_STATUSES }).merge(not_ended)
        end

        # An order for the plan that can still start a subscription: waiting for payment, late (an expired hold can still be
        # paid), or paid with its term not started yet. It belongs to whoever receives the plan, the buyer or the person named.
        def open_order
          pending_orders.detect { |order| recipient(order) == person && for_plan?(order) }
        end

        def for_plan?(order)
          order.line_items.any? { |line| line.purchasable.respond_to?(:product_id) && line.purchasable.product_id == plan.id }
        end

        def pending_orders
          base = platform.billing_orders.where(purpose: 'subscription', status: PENDING_STATUSES)
                         .where.not(id: SubscriptionPeriod.where.not(order_id: nil).select(:order_id))
          base.where(buyer_id: person.id).or(base.where(on_behalf_of: person))
        end

        def recipient(order) = order.on_behalf_of.is_a?(BetterTogether::Person) ? order.on_behalf_of : order.buyer
      end
    end
  end
end
