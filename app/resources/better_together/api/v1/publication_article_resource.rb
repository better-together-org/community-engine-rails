# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource for PublicationArticle
      class PublicationArticleResource < PublicationRecordResource
        model_name '::BetterTogether::PublicationArticle'
        self.parent_field = :publication_issue_id

        attributes :publication_issue_id, :identifier, :start_page, :position
        translatable_attribute :title
        rich_text :summary

        filter :publication_issue_id
        filter :identifier
      end
    end
  end
end
