# frozen_string_literal: true

module BetterTogether
  # Labels and dates for governance records.
  module GovernanceHelper
    def governance_options(group, values)
      values.map { |value| [t("better_together.governance.#{group}.#{value}"), value] }
    end

    # A term's first and last day, or its first day alone while it runs.
    def governance_term_range(term)
      mandate = term.governance_mandate
      from = if term.starts_at
               governance_date(term.starts_at, mandate.start_precision)
             else
               t('better_together.governance.board.unknown_date')
             end

      term.ends_at ? "#{from} - #{governance_date(term.ends_at, mandate.end_precision)}" : from
    end

    MEETING_CHOICES = 100

    # The events and pages the viewer may link to a meeting, newest first and capped.
    # Built once for the page: every meeting's form offers the same labelled events and pages.
    def governance_meeting_choices(body)
      events = policy_scope(BetterTogether::Event).where.not(starts_at: nil).reorder(starts_at: :desc)
      pages = policy_scope(BetterTogether::Page).reorder(created_at: :desc)

      { events: governance_offerable(events, body), pages: governance_offerable(pages, body) }
    end

    # The linked record stays selectable even when it is older than the capped list or hidden from the viewer.
    def governance_record_options(choices, linked)
      return choices if linked.nil? || choices.any? { |_label, id| id == linked.id }

      label = policy(linked).show? ? governance_record_label(linked) : t('better_together.governance.meetings.hidden')
      choices + [[label, linked.id]]
    end

    def governance_meeting_link(record)
      return t('better_together.governance.meetings.not_recorded') unless record
      return t('better_together.governance.meetings.hidden') unless policy(record).show?

      path = record.is_a?(BetterTogether::Page) ? render_page_path(record.slug) : event_path(record)
      link_to governance_record_label(record), path
    end

    def governance_attendance(meeting)
      return t('better_together.governance.meetings.not_recorded') if meeting.attendance_count.nil?

      t("better_together.governance.meetings.quorum_#{meeting.quorum_outcome}", number: meeting.attendance_count,
                                                                                required: meeting.quorum_required)
    end

    # Shows a date no more precisely than it is known.
    def governance_date(time, precision)
      day = time.utc.to_date

      case precision
      when 'year' then day.year.to_s
      when 'month' then l(day, format: '%B %Y')
      else l(day, format: :long)
      end
    end

    private

    def governance_offerable(scope, body)
      scope.where(platform_id: body.platform_id).limit(MEETING_CHOICES).to_a
           .select { |record| policy(record).show? }
           .map { |record| [governance_record_label(record), record.id] }
    end

    def governance_record_label(record)
      return record.title if record.is_a?(BetterTogether::Page)
      return record.name unless record.starts_at

      "#{record.name} (#{l(record.starts_at.to_date, format: :long)})"
    end
  end
end
