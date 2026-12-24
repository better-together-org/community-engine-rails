# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # The reason given on an automated report: which rules matched, never the words around them.
    module Reason
      private

      # Stored once and read by reviewers, so not written in the author's language.
      def reason(matches)
        I18n.with_locale(I18n.default_locale) do
          labels = matches.map do |match|
            I18n.t("better_together.monitoring_rules.matches.#{match.label}", value: match.value)
          end
          I18n.t('better_together.monitoring_rules.matched', matches: labels.uniq.to_sentence)
        end
      end
    end
  end
end
