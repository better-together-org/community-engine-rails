# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Serializes Broadcast for the JSON:API.
      class BroadcastResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Broadcast'

        attributes :subject, :body, :kind, :status, :community, :sender, :sent_by, :scheduled_at, :sent_at, :recipient_count, :audience
      end
    end
  end
end
