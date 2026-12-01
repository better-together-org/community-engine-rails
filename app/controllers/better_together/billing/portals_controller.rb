# frozen_string_literal: true

module BetterTogether
  module Billing
    # Sends the signed-in person to their processor's page for updating a card and reading invoices. Only their own
    # customer is ever used (see Portal::Open), so another person's portal cannot be reached whatever is sent.
    class PortalsController < ApplicationController
      include OwnerScoped

      after_action :verify_authorized

      def create
        authorize BetterTogether::Billing::Order, :index?
        redirect_to Portal::Open.call(platform: billing_owner, person: current_user.person, return_url: billing_hub_url(locale: I18n.locale)),
                    allow_other_host: true
      rescue Portal::Open::Unavailable => e
        BetterTogether.report_error(e, context: { person: current_user.person.id })
        redirect_to billing_hub_path(locale: I18n.locale), alert: t('better_together.billing.portal.unavailable')
      end
    end
  end
end
