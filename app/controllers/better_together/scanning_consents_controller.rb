# frozen_string_literal: true

module BetterTogether
  # A member gives or withdraws their own consent to the platform's third-party scanning service.
  class ScanningConsentsController < ApplicationController
    before_action :authenticate_user!
    after_action :verify_authorized

    def create
      authorize person, :update?
      # The service named on the screen the member answered, not one chosen since.
      return head(:not_found) unless third_party && third_party.name == params[:provider]

      BetterTogether::ContentMonitoring::Consent.give!(person, platform, third_party.name)
      back_to_settings('given')
    end

    def destroy
      authorize person, :update?
      BetterTogether::ContentMonitoring::Consent.withdraw!(person, platform)
      back_to_settings('withdrawn')
    end

    private

    def person
      current_user.person
    end

    def platform
      @platform ||= ::Current.platform || ::Current.host_platform
    end

    def third_party
      BetterTogether::ContentMonitoring.providers.find do |provider|
        provider.name == platform.content_monitoring_provider && !provider.self_hosted?
      end
    end

    def back_to_settings(outcome)
      redirect_to settings_path(locale: I18n.locale, anchor: 'preferences'),
                  notice: t("better_together.content_checks.#{outcome}"), status: :see_other
    end
  end
end
