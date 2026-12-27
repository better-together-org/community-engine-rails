# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # Serializes the Community class
      class CommunityResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Community'

        # A community subtype (a governing body, or a host's own) is served as a community.
        def self.resource_klass_for_model(_model) = self

        # Lists omit background communities; a lookup by id still works (memberships point at them).
        def self.records(options = {})
          visible = super
          options.dig(:context, :community_listing) ? visible.foreground : visible
        end

        # Translated attributes
        attributes :name, :description

        # Standard attributes
        attributes :slug, :identifier, :privacy, :protected, :host

        # Virtual attributes for attachments
        attribute :profile_image_url
        attribute :cover_image_url
        attribute :logo_url

        # Publisher inputs, write-only (the image URLs above are what is returned): base64 images, a street
        # address for the location (Locatable::AddressData) and the contact details (ContactData).
        WRITE_ONLY = %i[
          logo_data logo_filename cover_image_data cover_image_filename profile_image_data profile_image_filename
          address_data contact_data
        ].freeze
        attributes(*WRITE_ONLY)

        # The settlement the community is located at, read and write (Locatable::SettlementLocation)
        attribute :settlement_identifier

        def fetchable_fields
          super - WRITE_ONLY
        end

        # Relationships
        has_one :creator, class_name: 'Person'
        has_many :members, relation_name: :person_members, class_name: 'Person'
        has_many :person_community_memberships
        # TODO: Enable when corresponding resources are created
        # has_many :calendars

        # Filters
        filter :privacy
        filter :protected
        filter :host
        filter :slug, apply: lambda { |records, value, _options|
          matching_ids = records.i18n.where(slug: Array(value)).pluck(:id)
          records.where(id: matching_ids)
        }
        filter :creator_id

        # ActionText returns an ActionText::RichText object; serialize as plain text for JSON consumers.
        def description
          @model.description&.to_plain_text.to_s
        end

        def description=(value)
          @model.description = value
        end

        # Custom attribute methods
        def profile_image_url
          attachment_url(:profile_image)
        end

        def cover_image_url
          attachment_url(:cover_image)
        end

        def logo_url
          attachment_url(:logo)
        end

        # Fetchable fields (customize what's available to query)
        def self.fetchable_fields(context)
          super - [:protected] # Don't allow filtering by protected unless admin
        end

        # Creatable and updatable fields
        def self.creatable_fields(context)
          super - %i[slug protected host] # These are system-managed
        end

        def self.updatable_fields(context)
          creatable_fields(context)
        end
      end
    end
  end
end
