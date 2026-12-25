# frozen_string_literal: true

module BetterTogether
  module Api
    module V1
      # JSONAPI resource for Content::Block (all STI types)
      #
      # Exposes the full block attribute surface for headless CMS operations.
      # Blocks are identified by their UUID and their concrete type is exposed
      # via the `block_type` attribute (e.g. "BetterTogether::Content::AccordionBlock").
      #
      # Translatable attributes (Markdown, Hero, Image, Css, Html, MermaidDiagram)
      # are exposed via locale-suffixed attributes (e.g. markdown_source_en, heading_fr).
      #
      # Storext content_data attributes (accordion_items_json, alert_level, video_url, etc.)
      # are exposed as flat attributes. Writes go through `block_params` in the controller
      # which uses `extra_permitted_attributes` for whitelisting.
      #
      # Position on a page is managed via the PageBlock join — use the page_blocks endpoint
      # or the page update endpoint (page_blocks_attributes) for ordering.
      # rubocop:disable-next Metrics/ClassLength
      class BlockResource < ::BetterTogether::Api::ApplicationResource
        model_name '::BetterTogether::Content::Block'

        # ── Core identity ────────────────────────────────────────────────────────
        # :type is a JSONAPI reserved keyword — expose STI discriminator as :block_type instead.
        #
        # block_type= is pre-defined before attribute() so JSONAPI-Resources'
        # `unless method_defined?` guard preserves our STI-switching setter.
        # On create, the payload sends block_type first; our setter re-instantiates
        # @model as the correct STI subclass so subsequent attribute setters
        # (e.g. markdown_source_en=) find their Mobility/Storext methods.
        define_method(:block_type=) do |value|
          return unless value

          class_name = self.class.resolve_block_class(value)
          klass      = class_name&.safe_constantize
          unless klass && klass < ::BetterTogether::Content::Block
            raise JSONAPI::Exceptions::InvalidFieldValue.new(:block_type, value)
          end

          if @model.new_record? && !@model.is_a?(klass)
            @model = klass.new
          else
            @model.type = klass.name
          end
        end

        attribute :block_type, delegate: :type
        attributes :identifier, :privacy, :visible, :protected

        # Computed label describing the block type (demodulized underscored).
        # block_name is a real instance method on Content::Block so delegation works.
        attribute :block_name, delegate: :block_name

        # ── Storext content_data attrs (all STI subtypes, guarded) ──────────────
        # jsonapi-resources 0.10.x ignores block arguments to `attribute`, so we
        # must pre-define the instance method with a respond_to? guard before calling
        # `attribute` — the `unless method_defined?(attr)` check inside `attribute`
        # will then leave our guard intact.
        def self.safe_attribute(*names)
          names.each do |name|
            define_method(name) { @model.respond_to?(name) ? @model.public_send(name) : nil }
            define_method("#{name}=") { |v| @model.public_send("#{name}=", v) if @model.respond_to?("#{name}=") }
            attribute(name)
          end
        end

        safe_attribute :heading, :accordion_items_json, :open_first,
                       :alert_level, :body_text, :dismissible,
                       :subheading, :primary_button_label, :primary_button_url,
                       :secondary_button_label, :secondary_button_url, :layout,
                       :quote_text, :attribution_name, :attribution_title, :attribution_organization,
                       :stats_json, :columns,
                       :video_url, :caption, :aspect_ratio,
                       :display_style, :item_limit, :show_view_more_link, :view_more_url,
                       :community_scope_id, :resource_ids, :people_filter, :people_order,
                       :event_scope, :posts_scope,
                       :card_image_shape, :show_hosts, :show_privacy, :show_location, :show_summary,
                       :checklist_id, :navigation_area_id, :upload_id, :open_inline,
                       :image_ids, :lightbox,
                       :template_path,
                       :diagram_source, :theme, :auto_height,
                       :markdown_file_path, :auto_sync_from_file,
                       :html_content, :cta_url,
                       :placement, :link_label

        # ── Translatable attrs (Mobility — via locale suffix accessors) ──────────
        # Pre-define both getter AND setter with respond_to? guards before calling
        # attribute() — JSONAPI-Resources 0.10.x checks `unless method_defined?` for
        # both, so our guards are preserved and unguarded delegation is never installed.
        %w[en fr es uk].each do |locale|
          %i[markdown_source heading cta_text content attribution attribution_url link_url alt_text caption
             diagram_source label description tab_label].each do |base|
            full = :"#{base}_#{locale}"
            define_method(full) { @model.respond_to?(full) ? @model.public_send(full) : nil }
            define_method(:"#{full}=") { |v| @model.public_send(:"#{full}=", v) if @model.respond_to?(:"#{full}=") }
            attribute full
          end
        end

        # ── Write-only base64 image input ────────────────────────────────────────
        # The JSON:API cannot upload files, so image blocks take media_data and hero blocks background_image_data
        # (base64, JPEG/PNG/WebP) with an optional filename. Send block_type first. Never returned.
        WRITE_ONLY_FIELDS = %i[media_data media_filename background_image_data background_image_filename].freeze

        WRITE_ONLY_FIELDS.each do |field|
          define_method(field) { nil }
          define_method(:"#{field}=") do |value|
            unless @model.respond_to?(:"#{field}=")
              raise JSONAPI::Exceptions::InvalidFieldValue.new(field, 'is not valid for this block type')
            end

            @model.public_send(:"#{field}=", value)
          end
          attribute field
        end

        def fetchable_fields
          super - WRITE_ONLY_FIELDS
        end

        # ── Associations ─────────────────────────────────────────────────────────
        has_many :pages
        has_many :page_blocks, class_name: 'PageBlock'
        has_one :creator, class_name: 'Person'

        # ── Filters ──────────────────────────────────────────────────────────────
        filter :block_type, apply: lambda { |records, value, _options|
          classes = Array(value).map { |v| resolve_block_class(v) }.compact
          classes.any? ? records.where(type: classes) : records
        }
        filter :privacy
        filter :identifier

        # Filter blocks by page — supports ?filter[page_id]=<uuid>
        filter :page_id, apply: lambda { |records, value, _options|
          records.joins(:page_blocks).where(
            better_together_content_page_blocks: { page_id: value }
          )
        }

        # ── Field permissions ─────────────────────────────────────────────────────
        def self.creatable_fields(_context) # rubocop:disable Metrics/MethodLength
          %i[
            block_type identifier privacy visible
            heading accordion_items_json open_first
            alert_level body_text dismissible
            subheading primary_button_label primary_button_url
            secondary_button_label secondary_button_url layout
            quote_text attribution_name attribution_title attribution_organization
            stats_json columns
            video_url caption aspect_ratio
            display_style item_limit show_view_more_link view_more_url
            community_scope_id resource_ids people_filter people_order event_scope posts_scope
            card_image_shape show_hosts show_privacy show_location show_summary
            checklist_id navigation_area_id upload_id open_inline image_ids lightbox template_path
            diagram_source theme auto_height markdown_file_path auto_sync_from_file
            html_content cta_url placement link_label
            markdown_source_en markdown_source_fr markdown_source_es markdown_source_uk
            heading_en heading_fr heading_es heading_uk
            cta_text_en cta_text_fr cta_text_es cta_text_uk
            content_en content_fr content_es content_uk
            attribution_en attribution_fr attribution_es attribution_uk
            label_en label_fr label_es label_uk description_en description_fr description_es description_uk
            tab_label_en tab_label_fr tab_label_es tab_label_uk
            attribution_url_en attribution_url_fr attribution_url_es attribution_url_uk
            link_url_en link_url_fr link_url_es link_url_uk
            media_data media_filename background_image_data background_image_filename
            alt_text_en alt_text_fr alt_text_es alt_text_uk
            caption_en caption_fr caption_es caption_uk
            diagram_source_en diagram_source_fr diagram_source_es diagram_source_uk
          ]
        end

        def self.updatable_fields(context)
          creatable_fields(context) - %i[block_type]
        end

        # Resolve a short or full block type name to its full Rails STI class name.
        # Accepts: "Markdown", "Content::Markdown", "BetterTogether::Content::Markdown"
        def self.resolve_block_class(value)
          return value if value.nil?

          name = value.to_s
          return name if name.start_with?('BetterTogether::')

          name = "Content::#{name}" unless name.start_with?('Content::')
          "BetterTogether::#{name}"
        end
      end

      # JSONAPI-Resources STI aliases — must live in the same file as BlockResource
      # so Zeitwerk loads them together.  Any new Content::Block STI subtype must
      # be added here.
      AccordionBlockResource      = BlockResource
      AlertBlockResource          = BlockResource
      CallToActionBlockResource   = BlockResource
      ChecklistBlockResource      = BlockResource
      CommunitiesBlockResource    = BlockResource
      CssResource                 = BlockResource
      EventsBlockResource         = BlockResource
      FileDownloadBlockResource   = BlockResource
      HeroResource                = BlockResource
      HtmlResource                = BlockResource
      ImageGalleryBlockResource   = BlockResource
      IframeBlockResource         = BlockResource
      ImageResource               = BlockResource
      MarkdownResource            = BlockResource
      PdfReaderBlockResource      = BlockResource
      MermaidDiagramResource      = BlockResource
      NavigationAreaBlockResource = BlockResource
      PeopleBlockResource         = BlockResource
      PostsBlockResource          = BlockResource
      QuoteBlockResource          = BlockResource
      RichTextResource            = BlockResource
      StatisticsBlockResource     = BlockResource
      TemplateResource            = BlockResource
      VideoBlockResource          = BlockResource
    end
  end
end
