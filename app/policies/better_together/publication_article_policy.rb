# frozen_string_literal: true

module BetterTogether
  # Access control for publication articles, which follow their issue
  class PublicationArticlePolicy < PlatformRecordPolicy
    include PublicationAccess

    # Articles of the issues the actor may read.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        issues = PublicationIssuePolicy::Scope.new(robot || user, BetterTogether::PublicationIssue.all).resolve
        platform_scoped.where(publication_issue_id: issues.select(:id))
      end
    end

    private

    def publication = record.is_a?(Class) ? nil : record.publication
    def visibility_source = record.issue
    def parent_readable? = PublicationPolicy.new(robot || user, publication).show?
  end
end
