# frozen_string_literal: true

module BetterTogether
  # Access control for publication volumes, which follow their publication
  class PublicationVolumePolicy < PlatformRecordPolicy
    include PublicationAccess

    # Volumes of the publications the actor may list.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        publications = PublicationPolicy::Scope.new(robot || user, BetterTogether::Publication.all).resolve
        platform_scoped.where(publication_id: publications.select(:id))
      end
    end

    private

    def publication = record.is_a?(Class) ? nil : record.publication
    def visibility_source = publication
    def parent_readable? = true
  end
end
