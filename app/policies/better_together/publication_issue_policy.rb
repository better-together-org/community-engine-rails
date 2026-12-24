# frozen_string_literal: true

module BetterTogether
  # Access control for publication issues
  class PublicationIssuePolicy < PlatformRecordPolicy
    include PublicationAccess

    # Published issues the actor may read, plus every issue they manage.
    class Scope < PlatformRecordPolicy::Scope
      include PublicationAccessScope

      def resolve
        volumes = PublicationVolumePolicy::Scope.new(user, BetterTogether::PublicationVolume.all).resolve
        readable = published_and_visible(BetterTogether::PublicationIssue.arel_table, issues_of_member_communities)
                   .where(publication_volume_id: volumes.select(:id))
        platform_scoped.where(id: readable.select(:id)).or(platform_scoped.where(id: managed_issue_ids))
      end

      private

      def issues_of_member_communities
        publications = BetterTogether::Publication.where(community_id: member_community_ids)
        volumes = BetterTogether::PublicationVolume.where(publication_id: publications.select(:id))
        BetterTogether::PublicationIssue.where(publication_volume_id: volumes.select(:id))
      end

      def managed_issue_ids
        volumes = BetterTogether::PublicationVolume.where(publication_id: managed_publication_ids)
        platform_scoped.where(publication_volume_id: volumes.select(:id)).select(:id)
      end
    end

    private

    def publication = record.is_a?(Class) ? nil : record.publication
    def visibility_source = record

    def parent_readable?
      PublicationPolicy.new(user, publication).show?
    end
  end
end
