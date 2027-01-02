# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource for PublicationIssue
      class PublicationIssueResource < PublicationRecordResource
        model_name '::BetterTogether::PublicationIssue'
        self.parent_field = :publication_volume_id

        attributes :publication_volume_id, :upload_id, :number, :issue_date, :page_count, :privacy, :published_at
        translatable_attribute :title
        rich_text :overview

        filter :publication_volume_id
        filter :number
      end
    end
  end
end
