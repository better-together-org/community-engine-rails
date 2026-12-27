# frozen_string_literal: true

module BetterTogether
  module Api
    # Refuses JSONAPI writes that would attribute a record to someone else. A new record may only name the
    # signed-in person; an existing one only the person it already names.
    module IdentityLinkGuard
      extend ActiveSupport::Concern

      IDENTITY_LINKS = %w[creator sender].freeze

      included do
        before_action :refuse_reattribution, only: %i[create update]
      end

      private

      def refuse_reattribution
        named = identity_links_in_payload
        return if named.empty?
        return if named.all? { |name, id| id == permitted_identity(name) }

        render json: { errors: [{ status: '403', title: 'Forbidden',
                                  detail: 'A record cannot be attributed to someone else.' }] },
               status: :forbidden
      end

      def identity_links_in_payload
        data = params[:data]
        linked = data.respond_to?(:key?) ? data[:relationships] : nil
        return {} unless linked.respond_to?(:keys)

        linked.keys.filter_map do |key|
          name = JSONAPI.configuration.key_formatter.unformat(key).to_s
          [name, linked.dig(key, :data, :id)&.to_s] if IDENTITY_LINKS.include?(name)
        end.to_h
      end

      # Looked up through the policy scope, so the answer says nothing about records the caller cannot see.
      def permitted_identity(name)
        person = current_user&.person
        return person && person.id.to_s if action_name == 'create'

        record = visible_record
        record && record.public_send("#{name}_id").to_s
      end

      def visible_record
        resource = self.class.name.sub(/Controller\z/, '').singularize.concat('Resource').constantize
        policy_scope(resource._model_class).find_by(id: params[:id])
      end
    end
  end
end
