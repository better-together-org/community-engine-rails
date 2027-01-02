# frozen_string_literal: true

module BetterTogether
  module Billing
    # Makes an order's invoice and receipt again in another language. Rendering a PDF is slow, so the web request only
    # records that it was asked for and this does the work, on the billing queue. All or nothing: a failure part way
    # leaves the order in its old language with its old documents, and the job is retried. Safe to run twice.
    class RegenerateOrderDocumentsJob < ApplicationJob
      queue_as :billing

      def perform(order_id, locale)
        order = BetterTogether::Billing::Order.find_by(id: order_id)
        locale = I18n.available_locales.find { |code| code.to_s == locale.to_s }
        regenerate(order, locale) if order && locale && order.documents_locale != locale.to_s
      end

      private

      def regenerate(order, locale)
        ActiveRecord::Base.transaction do
          order.update!(document_locale: locale.to_s)
          kinds_of(order).each { |kind| Orders::GenerateDocument.call(order, kind:, locale:) }
        end
      end

      # The kinds already made, or the one the order would get now.
      def kinds_of(order)
        kinds = [order.invoice_document, order.receipt_document].compact.map { |document| document.kind.to_sym }
        kinds.presence || [nil]
      end
    end
  end
end
