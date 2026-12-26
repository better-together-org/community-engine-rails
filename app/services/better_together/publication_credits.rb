# frozen_string_literal: true

module BetterTogether
  # What one person did in each of a list of issues: their roles on the issue and on each of its articles.
  class PublicationCredits
    def initialize(person, issues, viewer)
      @person = person
      @issues = issues
      @viewer = viewer
    end

    def issue_roles(issue)
      roles_on(issue)
    end

    # [article, roles] pairs in contents order.
    def articles(issue)
      credited_articles.fetch(issue.id, []).map { |article| [article, roles_on(article)] }
    end

    # How many of these records the person holds each role on.
    def self.totals(records, person, &)
      shown = records.select(&)
      roles = shown.index_by { |record| [record.class.name, record.id] }
      BetterTogether::Authorship.where(author: person, authorable: shown)
                                .pluck(:authorable_type, :authorable_id, :role)
                                .filter_map { |type, id, role| role if roles[[type, id]].class.contribution_roles.include?(role) }
                                .tally
    end

    private

    attr_reader :person, :issues, :viewer

    def roles_on(record)
      roles = credits.fetch([record.class.name, record.id], [])
      record.class.contribution_roles & roles
    end

    def credits
      @credits ||= BetterTogether::Authorship
                   .where(author: person,
                          authorable_type: %w[BetterTogether::PublicationIssue BetterTogether::PublicationArticle])
                   .pluck(:authorable_type, :authorable_id, :role)
                   .group_by { |type, id, _role| [type, id] }
                   .transform_values { |rows| rows.map(&:last) }
    end

    def credited_articles
      @credited_articles ||= listed_articles.group_by(&:publication_issue_id)
    end

    def credited_article_ids
      credits.keys.filter_map { |type, id| id if type == 'BetterTogether::PublicationArticle' }
    end

    # The viewer's credited articles on these issues, each pointing at the issue already loaded.
    def listed_articles
      by_id = issues.index_by(&:id)
      Pundit.policy_scope!(viewer, BetterTogether::PublicationArticle)
            .where(id: credited_article_ids, publication_issue_id: by_id.keys)
            .includes(:string_translations, :platform)
            .order(:position, :start_page)
            .each { |article| article.association(:issue).target = by_id[article.publication_issue_id] }
    end
  end
end
