# frozen_string_literal: true

module BetterTogether
  module Oidc
    # Tells a signed-in person, in plain words, why another app could not sign them in.
    class RefusalsController < ApplicationController
      REASONS = %w[provider_off wrong_platform not_registered no_account unconfirmed locked suspended not_a_member].freeze

      def show
        @reason = REASONS.include?(params[:reason]) ? params[:reason] : 'not_a_member'
        render status: :forbidden
      end
    end
  end
end
