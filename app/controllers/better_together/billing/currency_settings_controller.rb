# frozen_string_literal: true

module BetterTogether
  module Billing
    # Stewards choose which currencies their platform sells and gives credit in, and which one is the default.
    class CurrencySettingsController < ApplicationController
      include OwnerScoped

      after_action :verify_authorized

      def edit
        authorize BetterTogether::Billing::ProcessorSetting, :edit?
        load_choices(Configuration.enabled_currencies(billing_owner), Configuration.primary_currency(billing_owner))
      end

      def update
        authorize BetterTogether::Billing::ProcessorSetting, :update?
        result = Currencies::Update.call(platform: billing_owner, enabled: params[:enabled], primary: params[:primary])
        result.success? ? saved : refused(result)
      end

      private

      def saved
        redirect_to edit_billing_currencies_path(locale: I18n.locale), notice: t('better_together.billing.currencies.saved')
      end

      def refused(result)
        load_choices(Array(params[:enabled]).compact_blank, params[:primary].to_s)
        @errors = result.errors.map { |key, argument| t("better_together.billing.currencies.errors.#{key}", currency: argument) }
        render :edit, status: :unprocessable_content
      end

      # Enabling is decided before billing is on, like payment methods.
      def billing_available? = BetterTogether::Billing.configurable?(billing_owner)

      def load_choices(enabled, primary)
        @enabled = enabled
        @primary = primary
        @codes = (Pricing::SUPPORTED_CURRENCY_CODES | enabled).sort
      end
    end
  end
end
