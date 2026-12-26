# frozen_string_literal: true

module BetterTogether
  module ContentMonitoring
    # What in a text a reviewer should hear about.
    class Matcher
      Match = Data.define(:label, :value, :category, :severity)
      LINK_LIMIT = 8
      REPEATED_CHARACTER = /(\S)\1{29,}/
      REPEATED_WORDS_FROM = 20
      # The authority of a link, with or without a scheme, in any script.
      HOST = %r{(?:https?://|(?<![[:alnum:]@./-])www\.)([^\s/?#"'<>\\]+)}i

      # +signals+ are the spam heuristics, which suit what members write but not code-like blocks.
      def initialize(text, rules, signals: true)
        @signals = signals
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
        return linked?(unicode(rule.value)) if rule.kind_link_domain?

        words = rule.value.split.map { |word| Regexp.escape(word) }.join('\s+')
        lowered.match?(/(?<![[:alnum:]])#{words}(?![[:alnum:]])/)
      end

      def linked?(domain)
        hosts.any? { |host| host == domain || host.end_with?(".#{domain}") }
      end

      def links
        @links ||= BetterTogether::ContentSecurity::RuleEngine.detect_urls(text)
      end

      def hosts
        @hosts ||= text.scan(HOST).filter_map { |(authority)| host_of(authority) }.uniq
      end

      # Drops any user name, port and trailing punctuation.
      def host_of(authority)
        host = authority.split('@').last.to_s.split(':').first.to_s.downcase
        unicode(host.sub(/[^[:alnum:]]+\z/, '').delete_prefix('www.')).presence
      end

      # So an international domain matches however it was written.
      def unicode(host)
        Addressable::IDNA.to_unicode(host)
      rescue Addressable::IDNA::PunycodeBigOutput, ArgumentError
        host
      end

      def signal_matches
        return [] unless @signals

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
