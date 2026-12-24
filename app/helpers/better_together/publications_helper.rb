# frozen_string_literal: true

module BetterTogether
  # Paths and labels for publication pages.
  module PublicationsHelper
    def publication_page_path(publication)
      better_together.publication_path(publication.identifier, locale: I18n.locale)
    end

    def volume_page_path(volume)
      better_together.publication_volume_path(volume.publication.identifier, volume.number, locale: I18n.locale)
    end

    # With a start page, the address opens the reader there.
    def issue_page_path(issue, start_page: nil)
      better_together.publication_issue_path(issue.publication.identifier, issue.volume.number, issue.number,
                                             locale: I18n.locale, anchor: start_page && "page-#{start_page}")
    end

    def volume_label(volume)
      [t('better_together.publications.volume_number', number: volume.number), volume.year].compact.join(', ')
    end

    def issue_label(issue)
      t('better_together.publications.issue_number', number: issue.number)
    end

    def publication_summary(rich_text)
      truncate(rich_text&.to_plain_text.to_s.squish, length: 200)
    end

    # Credits in the order the record lists its roles.
    def publication_credits(record)
      credited = record.contribution_roles_with_contributors
      (record.class.contribution_roles & credited.keys).map { |role| [role, credited[role]] }
    end
  end
end
