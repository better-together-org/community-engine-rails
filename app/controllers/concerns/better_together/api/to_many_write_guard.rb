# frozen_string_literal: true

module BetterTogether
  module Api
    # Refuses JSONAPI writes that link records: listing existing ids in a to-many relationship re-points or
    # removes them without any policy check on those records. Create them through their own endpoint instead.
    module ToManyWriteGuard
      extend ActiveSupport::Concern

      RELATIONSHIP_WRITE_ACTIONS = %w[create_relationship update_relationship destroy_relationship].freeze

      included do
        before_action :refuse_linking_writes
      end

      private

      def refuse_linking_writes
        return unless RELATIONSHIP_WRITE_ACTIONS.include?(action_name) || to_many_payload?

        render json: { errors: [{ status: '403', title: 'Forbidden',
                                  detail: 'Relationships cannot be changed this way.' }] },
               status: :forbidden
      end

      def to_many_payload?
        return false unless %w[create update].include?(action_name)

        data = params[:data]
        linked = data.respond_to?(:key?) ? data[:relationships] : nil
        return false unless linked.respond_to?(:keys)

        linked.keys.any? { |key| to_many_relationship?(key) }
      end

      def to_many_relationship?(key)
        name = JSONAPI.configuration.key_formatter.unformat(key)
        resource = self.class.name.sub(/Controller\z/, '').singularize.concat('Resource').safe_constantize
        resource&._relationship(name).is_a?(JSONAPI::Relationship::ToMany)
      end
    end
  end
end
