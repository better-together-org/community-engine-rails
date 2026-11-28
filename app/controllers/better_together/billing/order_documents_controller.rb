# frozen_string_literal: true

module BetterTogether
  module Billing
    # Asks for the invoice and receipt of an order to be made again in another language (see RegenerateOrderDocumentsJob).
    # A steward who placed an order for someone who does not read the language it was made in, or the buyer, picks one of
    # the supported languages; the order remembers it once they are made, so documents made later stay in it. The documents
    # already made are kept, marked superseded, like any document that is replaced.
    #
    # Reached through the buyer's own order, or through a sale the platform's stewards manage.
    class OrderDocumentsController < ApplicationController
      include OwnerScoped

      before_action :set_order
      after_action :verify_authorized

      def create
        authorize @order, sale_route? ? :sale? : :show?
        locale = chosen_locale
        return redirect_back_to_order(alert: t('better_together.billing.order_documents.unknown_locale')) unless locale

        return redirect_back_to_order(alert: t('better_together.billing.order_documents.already_in_language')) if already_in?(locale)

        regenerate(locale)
        redirect_back_to_order(notice: t('better_together.billing.order_documents.regenerated', language: language_name(locale)))
      end

      private

      def sale_route? = params[:sale_id].present?

      def set_order
        @order = if sale_route?
                   billing_owner.billing_orders.sold_by_platform.find(params[:sale_id])
                 else
                   billing_owner.billing_orders.bought_by(current_user.person).find(params[:order_id])
                 end
      end

      def chosen_locale
        I18n.available_locales.find { |locale| locale.to_s == params[:document_locale].to_s }
      end

      def already_in?(locale) = @order.documents_locale == locale.to_s

      # Rendering is slow, so it happens on the billing queue; the page says so and the documents appear when it is done.
      def regenerate(locale) = RegenerateOrderDocumentsJob.perform_later(@order.id, locale.to_s)

      def language_name(locale) = I18n.t("locales.#{locale}", default: locale.to_s)

      def redirect_back_to_order(**flash)
        path = sale_route? ? billing_sale_path(@order, locale: I18n.locale) : billing_order_path(@order, locale: I18n.locale)
        redirect_to path, **flash
      end
    end
  end
end
