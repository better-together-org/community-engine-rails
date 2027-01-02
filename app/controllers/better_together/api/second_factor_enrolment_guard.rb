# frozen_string_literal: true

module BetterTogether
  module Api
    # The API follows the screens: a manager who owes a second factor sets it up there first.
    module SecondFactorEnrolmentGuard
      extend ActiveSupport::Concern

      included { before_action :require_second_factor_enrolment }

      private

      def require_second_factor_enrolment
        return unless BetterTogether::SecondFactorGate.enrolment_due?(current_user, session_sign_in_methods)

        render json: { errors: [{ status: '403', code: 'second_factor_enrolment_required',
                                  title: t('better_together.second_factors.required_for_managers') }] },
               status: :forbidden
      end

      # As on the screens, but only when the session cookie is the credential and belongs to this
      # account. A request carrying a token says nothing about how its holder signed in.
      def session_sign_in_methods
        return if request.authorization.present? || request.env['warden']&.user(:user) != current_user

        session[BetterTogether::Oidc::METHODS]
      end
    end
  end
end
