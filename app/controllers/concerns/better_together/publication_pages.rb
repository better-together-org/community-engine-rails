# frozen_string_literal: true

module BetterTogether
  # Lookups shared by the public publication pages. A record the visitor may not see is not found.
  module PublicationPages
    extend ActiveSupport::Concern

    included do
      helper BetterTogether::PublicationsHelper
    end

    private

    def publication_by(identifier)
      BetterTogether::Publication.find_by(platform_id: Current.platform&.id, identifier:)
    end

    # Authorizes a record the visitor may see; otherwise renders the not-found page and returns nil.
    def visible_or_not_found(record)
      unless record && policy(record).show?
        skip_authorization
        render_not_found
        return
      end

      authorize record, :show?
      record
    end
  end
end
