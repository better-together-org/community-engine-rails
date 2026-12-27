# frozen_string_literal: true

module BetterTogether
  # Formatting and images on a reply. `content` keeps the plain words, which notices, search, exports and
  # the API use. Only files uploaded here are accepted, so every picture passes upload scanning.
  module CommentFormatting
    extend ActiveSupport::Concern

    MAX_RICH_BYTES = 50_000
    # Media of its own, and classes or styles that could lay a link over the page.
    REFUSED_MARKUP = 'img, picture, video, audio, source, iframe, object, embed, svg, [class], [style], [id]'

    included do
      has_rich_text :rich_content

      validate :rich_content_within_limit, :rich_content_from_uploads_only
      before_validation :take_plain_words, unless: :removed?
      before_validation :drop_stale_formatting, on: :update, unless: :removed?
      # The rich text row is saved after the reply, so its change is remembered for the live update.
      before_save -> { @rich_changed = rich_words_changed? || @discard_formatting.present? }
      # After the earlier words are kept on any safety case, so a removed or replaced file is not lost first.
      after_update :destroy_formatting, if: -> { @discard_formatting }
    end

    # Always a string, so a packet can also say that formatting was taken away.
    def rich_content_html
      return '' if removed? || !rich_content.present?

      fragment = Nokogiri::HTML5.fragment(rich_content.body.to_html)
      fragment.css('action-text-attachment').remove
      # Files do not travel, so a picture-only reply keeps just its plain words.
      fragment.text.strip.empty? ? '' : fragment.to_html.strip
    end

    def rich_content_html=(html)
      if html.present?
        self.rich_content = html
      elsif rich_content.present?
        discard_formatting
      end
    end

    # Drops the formatting and its files when the reply is next saved.
    def discard_formatting
      @discard_formatting = true
    end

    # Files a safety case keeps when the reply is changed or removed.
    def evidence_blobs
      return [] unless rich_content.present?

      rich_content.body.attachables.grep(::ActiveStorage::Blob).uniq
    end

    private

    def destroy_formatting
      @discard_formatting = false
      rich_content.destroy! if rich_content&.persisted?
      association(:rich_text_rich_content).reset
    end

    # A plain reply saved unchanged through the editor gains only paragraphs, which is not an edit.
    def formatting_edited?
      return false unless rich_words_changed? && rich_content.body

      !rich_content.new_record? || (rich_content.body.fragment.source.css('*').map(&:name) - %w[div p br]).any?
    end

    # New plain words replace the formatting, which would otherwise keep showing the old ones.
    def drop_stale_formatting
      discard_formatting if content_changed? && !rich_words_changed? && rich_text_rich_content&.body.present?
    end

    # Remote pictures and media would skip upload scanning and tell their host who is reading.
    def rich_content_from_uploads_only
      return unless rich_words_changed? && rich_content.body

      body = rich_content.body
      return if body.attachables.all?(::ActiveStorage::Blob) && body.fragment.source.css(REFUSED_MARKUP).empty?

      errors.add(:content, :invalid)
    end

    def rich_words_changed?
      rich_text_rich_content&.changed? || false
    end

    def take_plain_words
      return unless rich_words_changed? && rich_content.body

      self.content = rich_content.to_plain_text.strip
    end

    def rich_content_within_limit
      return unless rich_words_changed?
      return if rich_content.body.to_s.bytesize <= MAX_RICH_BYTES

      errors.add(:content, :too_long, count: MAX_RICH_BYTES)
    end
  end
end
