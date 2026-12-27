# frozen_string_literal: true

module BetterTogether
  module Api
    # What the support API controllers share: the same policies as the pages, a request the caller
    # may not see reported as missing, and a record of staff reading one.
    module SupportRequestAccess
      extend ActiveSupport::Concern

      included do
        before_action :require_person

        rescue_from Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound do
          render json: { errors: [{ status: '404', title: 'Record not found' }] }, status: :not_found
        end
      end

      private

      # A client token with no person behind it has no requests of its own.
      def require_person
        return if current_user&.person

        render json: { errors: [{ status: '404', title: 'Record not found' }] }, status: :not_found
      end

      def visible(model)
        @policy_used = true
        BetterTogether::CredentialCommunityBound.apply(policy_scope(model))
      end

      def support_request(id)
        visible(BetterTogether::SupportRequest).find(id)
      end

      def record_staff_view(request)
        return unless policy(request).private_record?

        request.events.create!(action: 'viewed', actor: current_user.person)
      end

      def render_records(records)
        render json: { data: records.map { |record| resource_object(record) } }
      end

      def render_record(record, status: :ok)
        render json: { data: resource_object(record) }, status:
      end

      def render_invalid(errors)
        render json: { errors: errors.full_messages.map { |message| { status: '422', title: message } } },
               status: :unprocessable_entity
      end

      def new_attributes
        params.require(:data).require(:attributes)
      end
    end
  end
end
