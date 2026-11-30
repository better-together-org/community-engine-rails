# frozen_string_literal: true

module BetterTogether
  module Billing
    # The seller refunds a payment: for one made outside the platform this records what the seller says they handed
    # back; for one at a vendor processor it asks the processor (the refund is pending until the processor confirms).
    # Either way the order is settled. Repeating the same form (a double click) refunds once.
    class SaleRefundsController < ApplicationController
      include OwnerScoped

      before_action :set_sale
      after_action :verify_authorized

      def create
        authorize @sale, :refund?
        record_refund(refundable_payment)
        redirect_to billing_sale_path(@sale, locale: I18n.locale), notice: t('better_together.billing.sales.refund_recorded')
      rescue Refunds::Record::Refused, Refunds::Issue::Refused
        redirect_to billing_sale_path(@sale, locale: I18n.locale), alert: t('better_together.billing.sales.refund_refused')
      end

      private

      def record_refund(payment)
        raise Refunds::Record::Refused, 'a refund needs its form token' if params[:token].to_s.strip.blank?

        # A vendor's payment is refunded at the vendor (pending until it confirms); the rest is recorded as handed back.
        service = payment.remote? ? Refunds::Issue : Refunds::Record
        service.call(payment:, amount_cents: amount_cents(payment), idempotency_key: "refund:#{@sale.id}:#{params[:token]}",
                     reason:, recorded_by: current_user.person)
      end

      def set_sale
        @sale = billing_owner.billing_orders.sold_by_platform.find(params[:sale_id])
      end

      # A payment Community Engine settles itself (money handed back by the seller is recorded, credit goes back to the
      # buyer's balance), or a vendor's whose processor can make refunds.
      def refundable_payment
        payment = @sale.payments.find(params[:payment_id])
        raise ActiveRecord::RecordNotFound unless Billing.local_method?(payment.processor) || Refunds::Issue.refundable_here?(payment)

        payment
      end

      def amount_cents(payment)
        params[:amount].present? ? Currency.to_minor(params[:amount], payment.currency).to_i : payment.refundable_cents
      end

      def reason = Refund::REASONS.include?(params[:reason].to_s) ? params[:reason].to_s : nil
    end
  end
end
