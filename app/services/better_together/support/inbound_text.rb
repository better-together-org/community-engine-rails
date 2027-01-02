# frozen_string_literal: true

module BetterTogether
  module Support
    # What a person actually wrote in an email, and whether a person wrote it at all.
    module InboundText
      AUTOMATIC_SENDERS = /\A(mailer-daemon|postmaster|no-?reply|do-?not-?reply|bounces?)\b/i
      # An attribution line carries a date or an address, or has the quote right below it, so
      # ordinary sentences do not match.
      ATTRIBUTIONS = [
        /\A[[:space:]]*(On|El|Le)[[:space:]].*(\d|@).*(wrote|escribió|a écrit)[[:space:]]*:[[:space:]]*\z/,
        /(\d{4}|\d{1,2}\.\d{1,2}\.\d{2}|@).*(пише|написала|написав(\(-?ла\)|-ла)?)[[:space:]]*:[[:space:]]*\z/
      ].freeze
      BARE_ATTRIBUTION = /\A[[:space:]]*(On|El|Le)[[:space:]].*(wrote|escribió|a écrit)[[:space:]]*:[[:space:]]*\z/
      # Everything below one of these is the older message, marked line by line or not.
      SEPARATORS = [
        /\A-+[[:space:]]*(Original Message|Mensaje original|Message d.origine|Оригінальне повідомлення)[[:space:]]*-+/i,
        /\A_{10,}\z/
      ].freeze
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

      # What goes into the thread. A reply loses the message quoted below it; a new request keeps
      # forwarded text. Private links never enter a thread that staff can read. Mail attachments
      # are not kept, and the thread says so.
      def message_body(body, mail, reply:)
        note = I18n.t('better_together.support.email_attachments_dropped') if mail.attachments.any?
        # The note is part of the message, so it counts toward the longest one that can be saved.
        limit = BetterTogether::SupportMessage::MAX_BODY - (note ? note.length + 2 : 0)

        [written(body, reply:, limit:).presence, note].compact.join("\n\n")
      end

      def written(body, reply: true, limit: BetterTogether::SupportMessage::MAX_BODY)
        lines = body.to_s.lines.map(&:chomp)
        lines = unquoted(lines) if reply
        lines.join("\n").gsub(PRIVATE_LINK, '').strip.truncate(limit)
      end

      def unquoted(lines)
        cut = lines.each_index.find { |index| separator?(lines[index]) || attribution?(lines, index) }
        lines = above_or_answer(lines, cut) if cut
        lines.reject { |line| line.start_with?('>') }
      end

      # An answer written below a quote has nothing above its attribution line. It is kept only when
      # the quote is marked line by line, so the older message cannot pass as the answer.
      def above_or_answer(lines, cut)
        above = lines.first(cut)
        return above if above.any?(&:present?) || separator?(lines[cut]) || !quoted_below?(lines, cut)

        lines.drop(cut + 1)
      end

      def separator?(line) = SEPARATORS.any? { |pattern| line.match?(pattern) }

      def attribution?(lines, index)
        return true if ATTRIBUTIONS.any? { |pattern| lines[index].match?(pattern) }

        lines[index].match?(BARE_ATTRIBUTION) && quoted_below?(lines, index)
      end

      def quoted_below?(lines, index) = lines.drop(index + 1).find(&:present?).to_s.start_with?('>')
    end
  end
end
