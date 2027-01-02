# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Categories, for the people who may edit them on the site.
      class CategoryResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Category'

        # Subclasses are served as categories too.
        model_hint model: ::BetterTogether::EventCategory, resource: :category
        model_hint model: ::BetterTogether::Joatu::Category, resource: :category

        attributes :name, :identifier, :color, :icon, :position, :category_type

        filter :identifier

        # The model's own `type` column is the JSONAPI member name, so it is exposed as category_type.
        def category_type
          _model.type
        end

        def category_type=(value)
          return unless _model.new_record? && value.present?

          unless BetterTogether::Post.allowed_category_classes.include?(value)
            raise JSONAPI::Exceptions::InvalidFieldValue.new(:category_type, value)
          end

          _model.type = value
        end

        # Category policy has no per-record read rule for others, so a non-editor sees none.
        def self.records(options = {})
          user = options[:context][:current_user]
          return super if BetterTogether::CategoryPolicy.new(user, BetterTogether::Category).index?

          options[:context][:policy_used]&.call
          _model_class.none
        end

        # Neither is a column on the categories table.
        def self.sortable_fields(context)
          super - %i[name category_type]
        end

        def self.creatable_fields(_context)
          %i[name identifier color icon position category_type]
        end

        def self.updatable_fields(context)
          creatable_fields(context) - %i[identifier category_type]
        end
      end
    end
  end
end
