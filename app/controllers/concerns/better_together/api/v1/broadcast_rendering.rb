# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSON responses for the broadcast actions that JSON:API does not render itself.
      module BroadcastRendering
        extend ActiveSupport::Concern

        private

        # The same attributes and key format a JSON:API read returns.
        def render_broadcast(status)
          resource = BetterTogether::Api::V1::BroadcastResource.new(@broadcast, context)
          attributes = (resource.fetchable_fields - [:id]).to_h do |field|
            [JSONAPI.configuration.key_formatter.format(field.to_s), resource.public_send(field)]
          end
          render json: { data: { id: @broadcast.id, type: 'broadcasts', attributes: } }, status:
        end

        def render_errors(messages)
          errors = messages.map { |detail| { status: '422', title: 'Unprocessable', detail: } }
          render json: { errors: }, status: :unprocessable_content
        end
      end
    end
  end
end
