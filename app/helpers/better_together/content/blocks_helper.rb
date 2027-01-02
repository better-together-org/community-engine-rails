# frozen_string_literal: true

module BetterTogether
  module Content
    # Helpers for Content Blocks
    module BlocksHelper # rubocop:todo Metrics/ModuleLength
      include BetterTogether::Content::RecordBlocksHelper

      TEMPLATE_TRANSLATION_KEYS = {
        'better_together/content/blocks/template/default' => 'better_together.content.blocks.template.default',
        'better_together/content/blocks/template/host_community_contact_details' =>
          'better_together.content.blocks.template.host_community_contact_details',
        'better_together/static_pages/privacy' => 'better_together.static_pages.privacy',
        'better_together/static_pages/terms_of_service' => 'better_together.static_pages.terms_of_service',
        'better_together/static_pages/code_of_conduct' => 'better_together.static_pages.code_of_conduct',
        'better_together/static_pages/accessibility' => 'better_together.static_pages.accessibility',
        'better_together/static_pages/cookie_consent' => 'better_together.static_pages.cookie_consent',
        'better_together/static_pages/code_contributor_agreement' =>
          'better_together.static_pages.code_contributor_agreement',
        'better_together/static_pages/content_contributor_agreement' =>
          'better_together.static_pages.content_contributor_agreement',
        'better_together/static_pages/faq' => 'better_together.static_pages.faq',
        'better_together/static_pages/better_together' => 'better_together.static_pages.better_together',
        'better_together/static_pages/community_engine' => 'better_together.static_pages.community_engine',
        'better_together/static_pages/subprocessors' => 'better_together.static_pages.subprocessors'
      }.freeze

      def acceptable_image_file_types = BetterTogether::Attachments::Images::VALID_IMAGE_CONTENT_TYPES

      def temp_id_for(model, temp_id: SecureRandom.uuid) = model.persisted? ? model.id : temp_id

      # Tags and attributes an Html block may carry: text structure, tables, disclosure widgets, definition
      # lists, semantic inline text, sectioning elements and images with their size hints. Nothing that runs
      # code or loads another document (script, style, iframe, object, embed, form controls) and no data-* or
      # event-handler attributes; Rails' sanitizer also restricts href, src and cite to safe protocols.
      BLOCK_HTML_TAGS = %w[p br strong em b i u s del ins mark small sub sup abbr cite q time address kbd samp var
                           ul ol li dl dt dd a span h1 h2 h3 h4 h5 h6 img figure figcaption blockquote pre code
                           div nav section article aside header footer main details summary hr
                           table caption thead tbody tfoot tr th td colgroup col].freeze
      BLOCK_HTML_ATTRIBUTES = %w[href src alt width height loading decoding style title class target rel id role
                                 scope colspan rowspan headers span open datetime cite lang dir start type
                                 aria-label aria-current aria-labelledby aria-describedby aria-hidden].freeze

      # Sanitize HTML content for safe rendering in custom blocks
      def sanitize_block_html(html)
        sanitize(html.to_s, tags: BLOCK_HTML_TAGS, attributes: BLOCK_HTML_ATTRIBUTES)
      end

      # Very basic CSS sanitizer: strips dangerous patterns
      def sanitize_block_css(css)
        return '' if css.blank?

        sanitized = css.to_s.dup
        # Remove expression() and javascript: and url(javascript:...) patterns
        sanitized.gsub!(/expression\s*\(/i, '')
        sanitized.gsub!(/url\s*\(\s*javascript:[^)]*\)/i, 'url("")')
        sanitized
      end

      # Returns data attributes for mermaid controller if markdown contains mermaid diagrams
      def mermaid_controller_attributes(markdown)
        return {} unless markdown.contains_mermaid?

        { data: { controller: 'better-together--mermaid' } }
      end

      def template_options_for(block)
        block.class.available_templates.map do |path|
          key = TEMPLATE_TRANSLATION_KEYS.fetch(path, path.tr('/', '.'))
          [I18n.t(key, default: path.tr('/', ' ').tr('_', ' ').titleize), path]
        end
      end

      def iframe_embed_state(url)
        origin = BetterTogether::ContentSecurityPolicySources.origin_for_url(url)
        return { status: :invalid, origin: nil, allowed_sources: resolved_frame_sources } if origin.nil?

        {
          status: iframe_origin_allowed?(origin) ? :allowed : :blocked,
          origin: origin,
          allowed_sources: resolved_frame_sources
        }
      end

      def resolved_frame_sources
        @resolved_frame_sources ||= BetterTogether::ContentSecurityPolicySources.frame_sources.flat_map do |source|
          source.respond_to?(:call) ? Array(instance_exec(&source)) : [source]
        end.uniq
      end

      def iframe_origin_allowed?(origin)
        current_origin = BetterTogether::ContentSecurityPolicySources.origin_for_url(request&.base_url)
        resolved_frame_sources.any? do |source|
          source == origin || (source == :self && current_origin.present? && current_origin == origin)
        end
      end

      def iframe_embed_cache_key(block, url)
        [block.cache_key_with_version, request&.base_url,
         BetterTogether::ContentSecurityPolicySources.origin_for_url(url), resolved_frame_sources]
      end

      # Returns a privacy-scoped, optionally community-scoped, limited collection
      # for a resource collection block.
      # What a block editor can choose, always including the file already placed so that saving never drops it.
      def selectable_uploads(block)
        selectable = BetterTogether::UploadPolicy::SelectableScope.new(pundit_user, BetterTogether::Upload)
        uploads = selectable.resolve.includes(file_attachment: :blob).to_a
        current = block.upload
        current && uploads.exclude?(current) ? [current, *uploads] : uploads
      end

      def resource_block_collection(block, resource_class, extra_scope: nil)
        ids = block.parsed_resource_ids

        # Chosen ids only narrow what the viewer may already see on this platform.
        scope = policy_scope(resource_class)
        if ids.any?
          scope = scope.where(id: ids)
          # A block's output may be cached for all, so held records are dropped even for those who could see them.
          scope = resource_class.without_held(scope) if resource_class.include?(BetterTogether::Holdable)
        end

        scope = apply_community_scope(scope, resource_class, block.scoped_community) if block.scoped_community.present?

        scope = extra_scope.call(scope) if extra_scope.present?
        scope.limit(block.item_limit)
      end

      private

      # Applies a community join/filter appropriate for the given resource_class.
      def apply_community_scope(scope, resource_class, community) # rubocop:disable Metrics/MethodLength, Metrics/AbcSize
        case resource_class.name
        when 'BetterTogether::Event'
          scope.joins(:event_hosts).where(better_together_event_hosts: { host_id: community.id,
                                                                         host_type: community.class.name })
        when 'BetterTogether::Post'
          scope.joins(:authorships)
               .where(better_together_authorships: { author_id: community.id,
                                                     author_type: community.class.name })
        when 'BetterTogether::Person'
          scope.joins(:person_community_memberships)
               .where(better_together_person_community_memberships: { community_id: community.id })
               .merge(BetterTogether::PersonCommunityMembership.current)
        when 'BetterTogether::Community'
          scope.where(id: community.id)
        else
          scope
        end
      end
    end
  end
end
