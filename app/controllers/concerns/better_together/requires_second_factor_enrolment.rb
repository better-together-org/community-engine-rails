# frozen_string_literal: true

module BetterTogether
  # Sends a manager who still owes a second factor to set one up, before anything else.
  module RequiresSecondFactorEnrolment
    extend ActiveSupport::Concern

    included do
      before_action :require_second_factor_enrolment, unless: :devise_controller?
    end

    private

    def require_second_factor_enrolment(record = nil)
      return unless second_factor_enrolment_due?(record)

      redirect_to BetterTogether::Engine.routes.url_helpers.second_factor_path(locale: I18n.locale),
                  status: :see_other, alert: t('better_together.second_factors.required_for_managers')
    end

    def second_factor_enrolment_due?(record = nil)
      SecondFactorGate.enrolment_due?(current_user, session[BetterTogether::Oidc::METHODS], record:)
    end
  end
end
