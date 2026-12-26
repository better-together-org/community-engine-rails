# frozen_string_literal: true

module BetterTogether
  # Access control for publications
  class PublicationPolicy < PlatformRecordPolicy
    include PublicationAccess

    # Publications the actor may list.
    class Scope < PlatformRecordPolicy::Scope
      include PublicationAccessScope

      def resolve
        table = BetterTogether::Publication.arel_table
        readable = published_and_visible(table, BetterTogether::Publication.where(community_id: member_community_ids))
        platform_scoped.where(id: readable.select(:id)).or(platform_scoped.where(id: managed_publication_ids))
      end
    end

    private

    def publication = record.is_a?(Class) ? nil : record
    def visibility_source = record
    def parent_readable? = true
  end
end
