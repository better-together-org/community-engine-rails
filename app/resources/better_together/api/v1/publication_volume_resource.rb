# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource for PublicationVolume
      class PublicationVolumeResource < PublicationRecordResource
        model_name '::BetterTogether::PublicationVolume'
        self.parent_field = :publication_id

        attributes :publication_id, :number, :year
        translatable_attribute :title
        rich_text :description

        filter :publication_id
        filter :number
        filter :year
      end
    end
  end
end
