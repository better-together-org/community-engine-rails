# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource controller for governed contribution records
      class AuthorshipsController < BetterTogether::Api::ApplicationController
        def index
          super
        end

        def show
          super
        end

        def create
          return head :forbidden if credited_record_elsewhere?

          super
        end

        def update
          return head :forbidden if credited_record_elsewhere?

          super
        end

        def destroy
          super
        end

        private

        # A credit may only be attached to a record of the platform serving the request.
        def credited_record_elsewhere?
          attributes = params.dig(:data, :attributes)
          return false if attributes.blank? || attributes[:authorable_id].blank?

          record = credited_record(attributes[:authorable_type], attributes[:authorable_id])
          record.respond_to?(:platform_id) && record.platform_id.present? && record.platform_id != Current.platform&.id
        end

        def credited_record(type, id)
          Rails.application.eager_load! unless Rails.env.production?
          model = ActiveRecord::Base.descendants.find do |klass|
            klass.name == type && klass.include?(BetterTogether::Authorable)
          end
          model&.find_by(id:)
        end
      end
    end
  end
end
