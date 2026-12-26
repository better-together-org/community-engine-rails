# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # What the publication record resources share: a parent named once, on create, and
      # rich text read and written as HTML.
      class PublicationRecordResource < ::BetterTogether::Api::ApplicationResource
        abstract

        class_attribute :parent_field, instance_writer: false

        # Translated and rich text fields are not columns, so they cannot be sorted on.
        def self.sortable_fields(context)
          super.select { |field| field == :id || _model_class.column_names.include?(field.to_s) }
        end

        # A page of records reads its titles and rich text in one query each.
        def self.records(options = {})
          rich = _model_class.reflect_on_association(:rich_text_translations) ? [:rich_text_translations] : []
          super.preload(:string_translations, *rich)
        end

        def self.rich_text(name)
          attribute name
          define_method(name) { @model.public_send(name)&.body&.to_html }
        end

        def self.creatable_fields(context)
          super - %i[created_at updated_at]
        end

        # A record stays under the parent it was created in.
        def self.updatable_fields(context)
          creatable_fields(context) - [parent_field, :identifier]
        end
      end
    end
  end
end
