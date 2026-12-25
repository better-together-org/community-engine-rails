# frozen_string_literal: true

module BetterTogether
  module Content
    # Gives rich text headings an id made from their words. The editor drops ids, so this is how a
    # link written in the editor (`#section-a`) can point at a heading.
    module HeadingAnchorsHelper
      PREFIX = 'section'

      def with_heading_anchors(content)
        fragment = Nokogiri::HTML5.fragment(content.to_s)
        seen = Hash.new(0)
        fragment.css('h1, h2, h3').each { |heading| anchor_heading(heading, seen) }
        fragment.to_html.html_safe # rubocop:disable Rails/OutputSafety -- parsed from already sanitized output
      end

      private

      def anchor_heading(heading, seen)
        slug = heading.text.parameterize
        return if heading['id'] || slug.blank?

        count = (seen[slug] += 1)
        heading['id'] = [PREFIX, slug, (count if count > 1)].compact.join('-')
      end
    end
  end
end
