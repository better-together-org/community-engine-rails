# frozen_string_literal: true

module BetterTogether
  module Billing
    # A person's own subscriptions: what they pay, when it renews, each period and its invoice, and cancelling and resuming.
    # Those a processor renews offer only cancel and resume (the policy refuses the rest). Only the payer's own are ever
    # loaded, so another person's subscription is a 404 whatever id is sent.
    class SubscriptionsController < ApplicationController
      include OwnerScoped
      include BackTo

      rescue_from(Subscriptions::ChangePlan::Refused) { |error| plan_change_refused(error.code) }

      before_action :set_term, except: :index
      after_action :verify_authorized

      def index
        authorize BetterTogether::Billing::SubscriptionTerm, :own?
        @terms = own_terms.includes(:plan, pay_subscription: :customer).order(created_at: :desc)
      end

      def show
        authorize @term
        @gate = agreement_gate if terms_to_review?
        @plan_options = Subscriptions::ChangePlan.options(@term)
        @method_options = Subscriptions::ChangeMethod.options(@term)
        @purchase_order = purchase_order unless @term.local?
      end

      def cancel
        authorize @term
        Subscriptions::Cancel.call(term: @term, by: current_user.person)
        redirect_to show_path, notice: t('better_together.billing.subscriptions.cancelled')
      rescue ::Pay::Error
        redirect_to show_path, alert: t('better_together.billing.subscriptions.processor_error')
      end

      def resume
        authorize @term
        Subscriptions::Resume.call(term: @term)
        redirect_to show_path, notice: t('better_together.billing.subscriptions.resumed')
      rescue Subscriptions::Resume::Refused
        redirect_to show_path, alert: t('better_together.billing.subscriptions.cannot_resume')
      rescue ::Pay::Error
        redirect_to show_path, alert: t('better_together.billing.subscriptions.processor_error')
      end

      # Choose another plan from the next period.
      def change_plan
        authorize @term
        price = chosen_price
        params[:when] == 'now' ? change_now(price) : change_next(price)
      end

      def withdraw_plan_change
        authorize @term, :change_plan?
        Subscriptions::ChangePlan.withdraw(term: @term)
        redirect_to show_path, notice: t('better_together.billing.subscriptions.plan_change_withdrawn')
      end

      # Later renewals are paid another way.
      def change_method
        authorize @term
        Subscriptions::ChangeMethod.call(term: @term, method: params[:payment_method])
        redirect_to show_path, notice: t('better_together.billing.subscriptions.method_changed')
      rescue Subscriptions::ChangeMethod::Refused => e
        redirect_to show_path, alert: t("better_together.billing.subscriptions.method_change_refused.#{e.code}")
      end

      # The payer accepts the agreements that changed; the renewal invoice is made at once.
      def accept_agreements
        authorize @term
        gate = agreement_gate
        return refuse_agreements unless accepted_everything_missing?(gate)

        gate.accept!(method: 'agreement_review', context: { request: })
        key = Subscriptions::GenerateRenewal.new_invoice?(term: @term) ? 'terms_accepted_invoice' : 'terms_accepted'
        redirect_to show_path, notice: t("better_together.billing.subscriptions.#{key}")
      rescue Checkout::AgreementGate::NotReady
        refuse_agreements
      end

      private

      # The screen this one was opened from rides along, so the back button still goes there after an action.
      def plan_change_refused(code) = redirect_to(show_path, alert: t("better_together.billing.subscriptions.plan_change_refused.#{code}"))
      def show_path = billing_subscription_path(@term, locale: I18n.locale, back_to: back_to_path(nil))

      # Moves now: a cheaper plan at once (with credit back), a more expensive one once the invoice for the difference is paid.
      def change_next(price)
        Subscriptions::ChangePlan.request(term: @term, price:)
        redirect_to show_path, notice: t('better_together.billing.subscriptions.plan_change_saved')
      end

      def change_now(price)
        outcome = Subscriptions::ChangePlan.now(term: @term, price:)
        amount = helpers.billing_amount(outcome.amount_cents, @term.currency)
        key = { invoiced: 'plan_change_invoiced', credited: 'plan_change_credited' }.fetch(outcome.mode, 'plan_change_done')
        target = outcome.mode == :invoiced ? billing_order_path(outcome.order, locale: I18n.locale, back_to: show_path) : show_path
        redirect_to target, notice: t("better_together.billing.subscriptions.#{key}", amount:)
      end

      # A price of this platform's plans; a bare plan_id (older links) means the plan's current price.
      def chosen_price
        plans = billing_owner.billing_plans.sold_by_platform
        return Price.where(product_id: plans.select(:id)).find(params[:price_id]) if params[:price_id].present?

        plans.find(params[:plan_id]).current_price || raise(ActiveRecord::RecordNotFound)
      end

      # The order that bought a subscription a processor renews: its renewals make no invoices here.
      def purchase_order
        billing_owner.billing_orders.bought_by(current_user.person).where(pay_subscription_id: @term.pay_subscription_id).newest_first.first
      end

      def own_terms
        billing_owner.billing_subscription_terms
                     .where(pay_customers: { owner_type: BetterTogether::Person.name, owner_id: current_user.person.id })
                     .joins(pay_subscription: :customer)
      end

      def set_term
        @term = own_terms.find(params[:id])
      end

      def agreement_gate = Subscriptions::OutstandingTerms.gate(@term)

      def terms_to_review?
        @term.periods.exists?(status: 'needs_agreement') || Subscriptions::OutstandingTerms.live?(@term)
      end

      def accepted_everything_missing?(gate)
        gate.missing.all? { |agreement| params[helpers.agreement_acceptance_param_name(agreement)] == '1' }
      end

      def refuse_agreements
        redirect_to show_path, alert: t('better_together.billing.subscriptions.accept_all')
      end
    end
  end
end
