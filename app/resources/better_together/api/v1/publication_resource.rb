# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource for Publication
      class PublicationResource < PublicationRecordResource
        model_name '::BetterTogether::Publication'
        self.parent_field = :community_id

        attributes :community_id, :identifier, :privacy, :published_at
        translatable_attribute :title
        rich_text :description

        filter :community_id
        filter :privacy
        filter :identifier
      end
    end
  end
end
