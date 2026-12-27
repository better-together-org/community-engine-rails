# frozen_string_literal: true

module BetterTogether
  # Carries out a second-factor reset once its hold has passed. A lost job leaves the factor in place.
  class MfaResetJob < ApplicationJob
    queue_as :default

    def perform(request_id)
      BetterTogether::MfaResetRequest.find_by(id: request_id)&.complete!
    end
  end
end
