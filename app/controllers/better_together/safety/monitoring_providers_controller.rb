# frozen_string_literal: true

module BetterTogether
  module Safety
    # A safety reviewer picks one of the providers the server operator defined, or none.
    class MonitoringProvidersController < ApplicationController
      before_action :authenticate_user!
      after_action :verify_authorized

      def update
        authorize BetterTogether::MonitoringRule.new(platform:), :create?
        name = params[:provider].to_s
        return head(:unprocessable_content) unless name.empty? || offered.include?(name)

        platform.update!(content_monitoring_provider: name.presence)
        ask_members_for(name)
        redirect_to_rules
      end

      private

      def redirect_to_rules
        redirect_to safety_monitoring_rules_path(locale: I18n.locale),
                    notice: t('better_together.monitoring_rules.provider.saved'), status: :see_other
      end

      def platform
        @platform ||= ::Current.platform || ::Current.host_platform
      end

      def offered
        BetterTogether::ContentMonitoring.providers.map(&:name)
      end

      # The agreement members accept or not has to exist before they can be asked.
      def ask_members_for(name)
        provider = BetterTogether::ContentMonitoring.providers.find { |known| known.name == name }
        BetterTogether::ContentMonitoring::Consent.agreement_for(platform) if provider && !provider.self_hosted?
      end
    end
  end
end
