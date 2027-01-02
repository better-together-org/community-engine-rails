# frozen_string_literal: true

module BetterTogether
  module Seeds
    # Publications and their volumes, issues and articles. A volume or issue is found again by its
    # number within its parent; a web export keeps only what the viewer's policy scopes return.
    module PublicationTypes
      def self.register
        register_publication
        register_volume
        register_issue
        register_article
        register_issue_page
      end

      def self.register_publication
        Registry.register(:publication) do
          model 'BetterTogether::Publication'
          attributes :privacy, :published_at
          translated :title, :description
          attachment :cover_image
          reference :community, to: :community
          viewer_scoped
        end
      end

      def self.register_volume
        Registry.register(:publication_volume) do
          model 'BetterTogether::PublicationVolume'
          natural_key :number, within: :publication, via_attribute: true
          attributes :number, :year
          translated :title, :description
          attachment :cover_image
          reference :publication, to: :publication
          viewer_scoped
        end
      end

      def self.register_issue
        Registry.register(:publication_issue) do
          model 'BetterTogether::PublicationIssue'
          natural_key :number, within: :volume, via_attribute: true
          attributes :number, :issue_date, :page_count, :privacy, :published_at
          translated :title, :overview
          attachment :cover_image
          reference :volume, to: :publication_volume
          reference :upload, to: :upload, optional: true
          viewer_scoped
        end
      end

      def self.register_article
        Registry.register(:publication_article) do
          model 'BetterTogether::PublicationArticle'
          attributes :start_page
          translated :title, :summary
          position :position
          reference :issue, to: :publication_issue
          viewer_scoped
        end
      end

      def self.register_issue_page
        Registry.register(:publication_issue_page) do
          model 'BetterTogether::PublicationIssuePage'
          natural_key :number, within: :issue, via_attribute: true
          attributes :number
          attachment :image
          reference :issue, to: :publication_issue
          viewer_scoped
        end
      end

      private_class_method :register_publication, :register_volume, :register_issue, :register_article,
                           :register_issue_page
    end
  end
end
