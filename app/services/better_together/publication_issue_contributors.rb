# frozen_string_literal: true

module BetterTogether
  # Who worked on an issue, grouped by page: the whole issue first, then each page,
  # then work whose page is not known.
  class PublicationIssueContributors
    Entry = Struct.new(:actor, :roles, :article)
    Group = Struct.new(:page, :kind, :credited)

    # The block says whether a record's credits may be shown.
    def initialize(issue, articles, &visible)
      @issue = issue
      @articles = articles.to_a
      @visible = visible
    end

    def groups
      @groups ||= begin
        collected = {}
        add_issue_credits(collected)
        add_article_credits(collected)
        collected.sort_by { |key, _| sort_key(key) }.map { |key, entries| group(key, entries) }
      end
    end

    def people_count = groups.flat_map(&:credited).map(&:actor).uniq.size

    private

    def add_issue_credits(collected)
      credits(@issue).each do |credit|
        pages = pages_in(credit.details.to_h['pages'])
        # An editor works on the whole issue; other work without a page is listed as such.
        pages = [credit.role == BetterTogether::Authorship::EDITOR_ROLE ? :issue : :unknown] if pages.empty?
        pages.each { |page| add(collected, page, credit, nil) }
      end
    end

    def add_article_credits(collected)
      @articles.each do |article|
        credits(article).each do |credit|
          pages = pages_in(credit.details.to_h['pages']).presence || [article.start_page || :unknown]
          pages.each { |page| add(collected, page, credit, article) }
        end
      end
    end

    def credits(record)
      return [] unless @visible.call(record)

      record.contributions.sort_by { |credit| [credit.position.to_i, credit.author&.name.to_s] }.select(&:author)
    end

    def add(collected, key, credit, article)
      entries = (collected[key] ||= [])
      entry = entries.find { |e| e.actor == credit.author && e.article == article }
      entries << (entry = Entry.new(credit.author, [], article)) unless entry
      entry.roles |= [credit.role]
    end

    # "3, 8-10" as stored on a credit.
    def pages_in(text)
      text.to_s.scan(/(\d+)(?:\s*[-–]\s*(\d+))?/).flat_map do |first, last|
        # A shortened or reversed range ("112-15") still names its first page.
        (first.to_i..[first.to_i, last.to_i].max).first(100)
      end.uniq
    end

    def sort_key(key)
      { issue: [0, 0], unknown: [2, 0] }.fetch(key) { [1, key] }
    end

    def group(key, entries)
      key.is_a?(Integer) ? Group.new(key, :page, entries) : Group.new(nil, key, entries)
    end
  end
end
