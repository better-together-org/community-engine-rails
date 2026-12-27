# frozen_string_literal: true

module BetterTogether
  module Api
    # The API follows the screens: a manager who owes a second factor sets it up there first.
    module SecondFactorEnrolmentGuard
      extend ActiveSupport::Concern

      included { before_action :require_second_factor_enrolment }

      private

      def require_second_factor_enrolment
        return unless BetterTogether::SecondFactorGate.enrolment_due?(current_user)

        render json: { errors: [{ status: '403', code: 'second_factor_enrolment_required',
                                  title: t('better_together.second_factors.required_for_managers') }] },
               status: :forbidden
      end
    end
  end
end
