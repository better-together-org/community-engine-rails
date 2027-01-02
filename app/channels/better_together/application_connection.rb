# frozen_string_literal: true

module BetterTogether
  # ActionCable connection for BetterTogether
  class ApplicationConnection < ActionCable::Connection::Base
    identified_by :current_person

    def connect
      self.current_person = find_verified_person
      logger.add_tags 'ActionCable', "Person #{current_person.id}"
    end

    protected

    def find_verified_person
      current_user = env['warden'].user
      if current_user && !second_factor_enrolment_due?(current_user)
        current_user.person || reject_unauthorized_connection
      else
        reject_unauthorized_connection
      end
    end

    private

    def second_factor_enrolment_due?(user)
      BetterTogether::SecondFactorGate.enrolment_due?(user, request.session[BetterTogether::Oidc::METHODS])
    end
  end
end
