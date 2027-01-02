# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # A person's own follows and mutes.
      class FollowResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Follow'

        attributes :state, :followable_type, :followable_id, :community_id

        filters :followable_type, :followable_id, :state
      end
    end
  end
end
