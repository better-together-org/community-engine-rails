# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # What in a text a reviewer should hear about.
    class Matcher
      Match = Data.define(:label, :value, :category, :severity)
      LINK_LIMIT = 8
      REPEATED_CHARACTER = /(\S)\1{29,}/
      REPEATED_WORDS_FROM = 20

      def initialize(text, rules)
        @text = text.to_s
        @lowered = @text.downcase
        @rules = rules
      end

      def matches
        rule_matches + signal_matches
      end

      private

      attr_reader :text, :lowered, :rules

      def rule_matches
        rules.select { |rule| matched?(rule) }
             .map { |rule| Match.new(rule.kind, rule.value, rule.category, rule.severity) }
      end

      def matched?(rule)
        return hosts.any? { |host| host == rule.value || host.end_with?(".#{rule.value}") } if rule.kind_link_domain?

        words = rule.value.split.map { |word| Regexp.escape(word) }.join('\s+')
        lowered.match?(/(?<![[:alnum:]])#{words}(?![[:alnum:]])/)
      end

      def links
        @links ||= BetterTogether::ContentSecurity::RuleEngine.detect_urls(text)
      end

      def hosts
        @hosts ||= links.filter_map do |link|
          URI.parse(link).host.to_s.downcase.delete_prefix('www.').presence
        rescue URI::InvalidURIError
          nil
        end.uniq
      end

      def signal_matches
        [signal('many_links', links.size > LINK_LIMIT), signal('repetition', repetitive?)].compact
      end

      def signal(label, found)
        Match.new(label, nil, 'spam_or_scam', 'low') if found
      end

      def repetitive?
        return true if text.match?(REPEATED_CHARACTER)

        words = lowered.scan(/[[:alnum:]]{3,}/)
        words.size >= REPEATED_WORDS_FROM && words.tally.values.max > words.size / 2
      end
    end
  end
end
