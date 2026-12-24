# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Broadcasts in the JSON:API. Recipients see only the message; the audience, schedule, status and
      # count are for those who may send. No individual sender is exposed.
      class BroadcastResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Broadcast'

        SENDER_FIELDS = %i[status audience scheduled_at recipient_count].freeze

        attributes :subject, :body, :kind, :community_id, :sent_at, *SENDER_FIELDS

        filter :kind

        def fetchable_fields
          return super if BetterTogether::BroadcastPolicy.new(context[:current_user], _model).create?

          super - SENDER_FIELDS
        end

        def self.sortable_fields(_context)
          %i[id created_at sent_at]
        end
      end
    end
  end
end
