# frozen_string_literal: true

module BetterTogether
  module Support
    # What a person actually wrote in an email, and whether a person wrote it at all.
    module InboundText
      AUTOMATIC_SENDERS = /\A(mailer-daemon|postmaster|no-?reply|do-?not-?reply|bounces?)\b/i
      QUOTE_STARTS = [/\A\s*On .+wrote:\s*\z/, /\A-+\s*Original Message\s*-+/i, /\A_{10,}\z/].freeze
      PRIVATE_LINK = %r{\S*/support/guest\?\S*}

      module_function

      # Out-of-office notices, bounces and mailing lists must never open or answer a request.
      def automatic?(mail)
        automatic_headers?(mail) || Array(mail.from).first.to_s.split('@').first.to_s.match?(AUTOMATIC_SENDERS)
      end

      def automatic_headers?(mail)
        header = ->(name) { mail.header[name].to_s.downcase }
        return true unless ['', 'no'].include?(header.call('Auto-Submitted'))
        return true if %w[List-Id X-Autoreply].any? { |name| header.call(name).present? }

        header.call('Precedence').match?(/bulk|list|junk|auto_reply/)
      end

      # Drops the quoted message below a reply, and any private link, which must not enter a
      # thread that staff can read.
      def written(body)
        lines = body.to_s.lines.map(&:chomp)
        cut = lines.index { |line| QUOTE_STARTS.any? { |pattern| line.match?(pattern) } }
        lines = lines.first(cut) if cut
        lines.reject { |line| line.start_with?('>') }.join("\n").gsub(PRIVATE_LINK, '').strip.truncate(20_000)
      end
    end
  end
end
