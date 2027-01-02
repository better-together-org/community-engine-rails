# frozen_string_literal: true

module BetterTogether
  module Content
    # Handles CRUD for content blocks independently of pages.
    # rubocop:todo-next Metrics/ClassLength
    class BlocksController < ResourceController
      ALLOWED_RESOURCE_SEARCH_CLASSES = [
        'BetterTogether::Event',
        'BetterTogether::Checklist',
        'BetterTogether::Community',
        'BetterTogether::Content::Image',
        'BetterTogether::Person',
        'BetterTogether::Post'
      ].freeze

      before_action :authenticate_user!
      before_action :disallow_robots
      before_action :set_block, only: %i[show edit update destroy]
      before_action :authorize_preview, only: [:preview_markdown]
      before_action only: %i[index], if: -> { Rails.env.development? } do
        resource_class.load_all_subclasses
      end

      def index
        @blocks = policy_scope(resource_collection)
      end

      def create
        @block = resource_class.new(processed_block_params)
        attach_signed_media(@block)
        authorize_resource

        if @block.save
          redirect_to content_block_path(@block),
                      notice: t('flash.generic.created', resource: t('resources.block'))
        else
          render :new
        end
      end

      def update
        if persist_prepared_block
          respond_to { |format| redirect_after_update(format) }
        else
          respond_to { |format| render_update_errors(format) }
        end
      end

      def new
        @block = resource_class.new(type: params[:block_type])

        respond_to(&:html)
      end

      def destroy
        @block.destroy unless @block.pages.any?

        redirect_to content_blocks_path, notice: t('flash.generic.destroyed', resource: t('resources.block'))
      end

      def preview_markdown # rubocop:todo Metrics/MethodLength
        markdown_content = params[:markdown]

        if markdown_content.blank?
          render json: { html: '<p class="text-muted mb-0"><em>Preview will appear here...</em></p>' }
          return
        end

        begin
          rendered_html = MarkdownRendererService.new(markdown_content).render_html
          render json: { html: rendered_html }
        rescue StandardError => e
          Rails.logger.error "Markdown preview error: #{e.message}"
          render json: {
            html: '<div class="alert alert-warning mb-0"><i class="fa fa-exclamation-triangle"></i> ' \
                  'Failed to render preview. Please check your markdown syntax.</div>'
          }, status: :unprocessable_entity
        end
      end

      # AJAX endpoint for resource_ids multi-select field in content blocks.
      # Filters available records by resource class and optional search term.
      def resource_search # rubocop:disable Metrics/AbcSize
        authorize resource_class, :resource_search?

        resource_class_name = params[:resource_class].to_s.strip
        search_term = params[:search].to_s.strip

        resource_klass = resolve_resource_class(resource_class_name)
        return render json: [], status: :unprocessable_content if resource_klass.nil?

        # Block visibility does not account for the pages a block sits on, so blocks stay with content managers.
        authorize resource_class, :search_blocks? if resource_klass <= BetterTogether::Content::Block

        scope = policy_scope(resource_klass)
        scope = scope.foreground if resource_klass <= BetterTogether::Community
        scope = search_term.present? ? search_scope(scope, search_term) : browse_order(resource_klass, scope)
        records = scope.limit(50).to_a
        # Read again: the search join loads only matching translations, and labels need them all at once.
        records = reload_in_order(resource_klass, records)
        options = records.map { |record| { value: record.id, text: record.try(:picker_label) || record.to_s } }

        render json: options
      end

      private

      # The list shown before anything is typed. People read best by name.
      def browse_order(resource_klass, scope)
        return scope unless resource_klass == BetterTogether::Person

        # The policy scope is SELECT DISTINCT, so the name order is applied around it.
        BetterTogether::Person.where(id: scope.reorder(nil).select(:id)).i18n.order(name: :asc)
      end

      def reload_in_order(resource_klass, records)
        found = resource_klass.where(id: records.map(&:id))
        found = found.preload(:string_translations) if resource_klass.reflect_on_association(:string_translations)
        found.index_by(&:id).values_at(*records.map(&:id))
      end

      def resolve_resource_class(class_name)
        return unless ALLOWED_RESOURCE_SEARCH_CLASSES.include?(class_name)

        class_name.constantize
      end

      def search_scope(scope, search_term)
        # Use Arel to safely construct ILIKE query for translation searches
        translations_table = Mobility::Backends::ActiveRecord::KeyValue::StringTranslation.arel_table
        scope.with_translations.references(:string_translations).where(
          translations_table[:value].matches("%#{search_term}%")
        )
      end

      def block_params # rubocop:todo Metrics/MethodLength
        permitted_params = params.require(:block).permit(
          # standalone-form-only helpers; the shared block attribute list
          # (identifier, privacy, visible, type, localized, storext, ...) comes
          # from Content::Block.permitted_attributes so it stays in lock-step
          # with the page builder (PagesController#block_permitted_attributes).
          :media, :media_signed_id, :markdown_source_type,
          *BetterTogether::Content::Block.permitted_attributes
        )

        # Handle markdown_source_type: explicitly clear the unused field so DB values are overwritten
        if permitted_params[:markdown_source_type].present?
          if permitted_params[:markdown_source_type] == 'inline'
            permitted_params[:markdown_file_path] = ''
            permitted_params[:auto_sync_from_file] = false
          elsif permitted_params[:markdown_source_type] == 'file'
            permitted_params.delete(:markdown_source)
          end
          permitted_params.delete(:markdown_source_type) # Remove the helper param
        end

        permitted_params
      end

      def processed_block_params
        block_params.except(:media_signed_id)
      end

      def persist_prepared_block
        @block.assign_attributes(processed_block_params)
        attach_signed_media(@block)
        @block.save
      end

      def redirect_after_update(format)
        notice = t('flash.generic.updated', resource: t('resources.block'))

        format.html { redirect_to content_block_path(@block), notice: }
        format.turbo_stream { redirect_to content_block_path(@block), notice: }
      end

      def render_update_errors(format)
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(helpers.dom_id(@block, 'form'), partial: 'form',
                                                                                    locals: { block: @block }),
                 status: :unprocessable_entity
        end
        format.html { render :edit, status: :unprocessable_entity }
      end

      def set_block
        @block = set_resource_instance
      end

      def attach_signed_media(record)
        signed_id = params.dig(:block, :media_signed_id)
        record.media.attach(signed_id) if signed_id.present?
      end

      def resource_class
        BetterTogether::Content::Block
      end

      def resource_collection
        super.with_translations
      end

      def authorize_preview
        authorize(resource_class, :preview_markdown?)
      end
    end
  end
end
