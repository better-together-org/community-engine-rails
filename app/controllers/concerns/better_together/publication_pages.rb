# frozen_string_literal: true

module BetterTogether
  # Lookups shared by the public publication pages. A record the visitor may not see is not found.
  module PublicationPages
    extend ActiveSupport::Concern
    include BetterTogether::ChecksRequiredAgreements

    included do
      helper BetterTogether::PublicationsHelper
      # As for posts: accept the publishing agreement before starting something new.
      before_action :check_publishing_agreement, only: %i[new create]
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

    # For a management action: hidden records are not found, visible ones need the permission.
    def manageable_or_not_found(record, query)
      return unless visible_or_not_found(record)

      authorize record, query
      record
    end

    def destroy_and_return(record, path)
      if record.destroy
        redirect_to path, notice: t('flash.generic.destroyed', resource: record.class.model_name.human),
                          status: :see_other
      else
        redirect_to path, alert: record.errors.full_messages.to_sentence, status: :see_other
      end
    end

    # The date field drops seconds, so an untouched time must not count as a change.
    def keep_published_time(attributes, record)
      stored = record.published_at
      attributes.delete(:published_at) if stored && attributes[:published_at] == stored.in_time_zone.strftime('%Y-%m-%dT%H:%M')
      attributes
    end

    def saved_notice(record, created:)
      t(created ? 'flash.generic.created' : 'flash.generic.updated', resource: record.class.model_name.human)
    end
  end
end
