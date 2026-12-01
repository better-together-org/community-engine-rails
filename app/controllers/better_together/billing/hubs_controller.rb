# frozen_string_literal: true

module BetterTogether
  module Billing
    # The signed-in person's billing page: their active plans, latest orders, store credit and what they have access to,
    # each with a link to its full page. Only their own are ever loaded.
    class HubsController < ApplicationController
      include OwnerScoped

      after_action :verify_authorized

      def show
        authorize BetterTogether::Billing::Order, :index?
        @terms = own_terms.limit(5)
        @orders = billing_owner.billing_orders.bought_by(person).newest_first.limit(5).to_a
        @add_ons = extras_for_held_plans
        @locked_add_ons = locked_extras
        @refunded_by_order = refunded_by_order(@orders)
        load_credit_and_access
      end

      private

      def person = current_user.person

      # Add-ons this person may buy on their own because they hold a plan the add-on extends.
      def extras_for_held_plans
        extra_prices.select { |extra| policy(extra).buy_alone? }.first(6)
      end

      # Add-ons for sale to this person that need something they do not hold yet, with why.
      def locked_extras
        extra_prices.filter_map { |extra| (reason = policy(extra).locked_reason) && [extra, reason] }.first(6)
      end

      def extra_prices
        billing_owner.billing_prices.sold_by_platform.active.extras.includes(:product).order(:amount_cents, :created_at).limit(20)
                     .select(&:purchasable?)
      end

      # What has been given back on each of these orders (money that failed to move is not counted).
      def refunded_by_order(orders)
        billing_owner.billing_orders.where(id: orders.map(&:id)).joins(payments: :refunds)
                     .where(Refund.arel_table[:status].in(Refund::COUNTED))
                     .group(Order.arel_table[:id]).sum(Refund.arel_table[:amount_cents])
      end

      def load_credit_and_access
        @credit_accounts = billing_owner.billing_credit_accounts.where(holder: person).order(:currency)
        @access_count = Entitlements::ForPerson.call(platform: billing_owner, person:).live.count
        @portal_available = Portal::Open.available?(platform: billing_owner, person:)
      end

      def own_terms
        billing_owner.billing_subscription_terms.local.joins(pay_subscription: :customer)
                     .where(pay_customers: { owner_type: BetterTogether::Person.name, owner_id: person.id })
                     .where(pay_subscriptions: { status: %w[active trialing past_due] })
                     .includes(:plan, pay_subscription: :customer).order(created_at: :desc)
      end
    end
  end
end
