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

    # A first-of-the-month date stands for the month.
    def publication_date(date)
      return unless date

      date.day == 1 ? l(date, format: t('better_together.publications.month_format')) : l(date, format: :long)
    end

    def publication_page_count(issue)
      t('better_together.publications.page_total', count: issue.page_count) if issue.page_count
    end

    # Credited names for one role, or nothing when the record hides its contributors.
    def publication_credit_names(record, role)
      return unless contributor_display_visible_for?(record)

      record.contribution_roles_with_contributors[role]&.map { |actor| identity_name(actor, context: :credit) }&.to_sentence
    end

    # "Page 5", opening the reader there when the viewer may read the file.
    def publication_page_link(issue, upload, readable, number, title: nil)
      label = t('better_together.publications.page_number', number:)
      return tag.span(label, class: 'text-body-secondary') unless readable

      name = title && t('better_together.publications.read_from_page', title:, number:)
      link_to label, pdf_viewer_path(upload, page: number),
              data: { turbo: false, pdf_reader: dom_id(issue, :reader) }, aria: { label: name }
    end

    # A credited name, linked only when the viewer may open the profile.
    def publication_actor_link(actor)
      path = mention_profile_path(actor) unless actor.is_a?(BetterTogether::Robot)
      name = identity_name(actor, context: :credit)
      path && name == actor.name ? link_to(name, path) : name
    end

    # One person's role, in the singular.
    def publication_role_name(role)
      t("better_together.contributions.role_names.#{role}", default: role.to_s.humanize)
    end

    # An issue's own cover, else the first cover among the others.
    def publication_volume_cover(volume, issues)
      [volume, *issues].find { |record| record.cover_image.attached? }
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
