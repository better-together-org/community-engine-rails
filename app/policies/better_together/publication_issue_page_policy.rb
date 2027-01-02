# frozen_string_literal: true

module BetterTogether
  # A page picture follows its issue. It shows the file's content, so a restricted file hides it too.
  class PublicationIssuePagePolicy < PlatformRecordPolicy
    include PublicationAccess

    # Pages of the issues the actor may read.
    class Scope < PlatformRecordPolicy::Scope
      def resolve
        issues = PublicationIssuePolicy::Scope.new(robot || user, BetterTogether::PublicationIssue.all).resolve
        platform_scoped.where(publication_issue_id: with_readable_file(issues).select(:id))
      end

      private

      # The same file rule as show?, so lists and exports never carry a restricted file's pages.
      def with_readable_file(issues)
        uploads = BetterTogether::Upload.arel_table
        allowed = uploads[:privacy].eq('public')
        allowed = allowed.or(uploads[:creator_id].eq(agent.id)) if agent
        issues = issues.reorder(nil)
        issues.where(upload_id: nil).or(issues.where(upload_id: BetterTogether::Upload.where(allowed).select(:id)))
      end
    end

    def show? = super && file_readable?
    alias download? show?

    private

    def publication = record.is_a?(Class) ? nil : record.publication
    def visibility_source = record.issue
    def parent_readable? = PublicationPolicy.new(robot || user, publication).show?

    def file_readable?
      file = record.is_a?(Class) ? nil : record.issue&.upload
      file.nil? || UploadPolicy.new(robot || user, file).download?
    end
  end
end
