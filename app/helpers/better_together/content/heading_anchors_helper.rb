# frozen_string_literal: true

module BetterTogether
  module Content
    # Gives rich text headings an id made from their words. The editor drops ids, so this is how a
    # link written in the editor (`#section-a`) can point at a heading.
    module HeadingAnchorsHelper
      PREFIX = 'section'

      def with_heading_anchors(content)
        fragment = Nokogiri::HTML5.fragment(content.to_s)
        # Kept for the whole view, so ids stay unique across all the blocks on a page.
        @heading_anchor_ids ||= Set.new
        @heading_anchor_ids.merge(fragment.css('[id]').map { |node| node['id'] })
        fragment.css('h1, h2, h3').each { |heading| anchor_heading(heading) }
        fragment.to_html.html_safe # rubocop:disable Rails/OutputSafety -- parsed from already sanitized output
      end

      private

      def anchor_heading(heading)
        slug = heading.text.parameterize
        return if heading['id'] || slug.blank?

        base = [PREFIX, slug].join('-')
        id = base
        count = 1
        id = "#{base}-#{count += 1}" while @heading_anchor_ids.include?(id)
        @heading_anchor_ids << id
        heading['id'] = id
      end
    end
  end
end
