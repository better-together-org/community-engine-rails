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

    # Shows a date no more precisely than it is known.
    def governance_date(time, precision)
      day = time.utc.to_date

      case precision
      when 'year' then day.year.to_s
      when 'month' then l(day, format: '%B %Y')
      else l(day, format: :long)
      end
    end
  end
end
