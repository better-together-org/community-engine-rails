# frozen_string_literal: true

require 'storext'

module BetterTogether
  module Content
    # Base class from which all other content blocks types inherit
    class Block < PlatformRecord # rubocop:disable Metrics/ClassLength
      include ::BetterTogether::Content::BlockAttributes
      include ::BetterTogether::Reportable

      has_many :page_blocks, foreign_key: :block_id, dependent: :destroy
      has_many :pages, through: :page_blocks

      # Platform-scoped uniqueness: the same identifier can exist on different platforms.
      # The old global unique DB index was removed in migration 20260606001006.
      validates :identifier,
                uniqueness: { scope: :platform_id },
                length: { maximum: 100 },
                allow_blank: true

      def identifier=(arg)
        super(arg.parameterize)
      end

      def to_partial_path
        "better_together/content/blocks/#{block_name}"
      end

      # Pundit policy lookup — all STI subclasses share BlockPolicy.
      # Without this, Pundit tries to find e.g. AlertBlockPolicy and raises.
      def self.policy_class
        BetterTogether::Content::BlockPolicy
      end

      # Code to be run for each child class
      def self.inherited(subclass)
        super
        inherit_translated_keys(subclass)
        # Your custom logic here, which will be available to all subclasses
        subclass.include ::BetterTogether::Content::BlockAttributes
      end

      # Mobility limits each translation association to the fields its own class declared, so a subclass that
      # declares more would stop reading its parent's (tab_label, an image's alt text). Hand the parent's list down.
      def self.inherit_translated_keys(subclass)
        %w[string_translations text_translations].each do |association|
          keys = instance_variable_get(:"@__#{association}_attributes")
          subclass.instance_variable_set(:"@__#{association}_attributes", keys.dup) if keys
        end
      end

      def self.block_name
        name.demodulize.underscore
      end

      def self.load_all_subclasses
        Rails.application.eager_load! # Ensure all models are loaded
      end

      def self.localized_block_attributes
        list = []

        descendants.each do |descendant|
          next unless descendant.respond_to? :localized_attribute_list

          list += descendant.localized_attribute_list
        end

        list.flatten
      end

      # Records of other seed types a block points at through `content_data` ids, as
      # { slot => { to: :seed_type, many: false } }. Each slot needs a reader and a writer (`slot=`) that map the
      # records to the stored ids, so a seed packet can name them by key. Subclasses override this.
      def self.seed_references
        {}
      end

      def self.storext_keys
        load_all_subclasses unless Rails.env.production?
        BetterTogether::Content::Block.storext_definitions.keys +
          descendants.map { |child| child.storext_definitions.keys }.flatten
      end

      def self.extra_permitted_attributes
        load_all_subclasses unless Rails.env.production?
        block_attrs = %i[background_image_file]
        (super + block_attrs + descendants.map(&:extra_permitted_attributes).flatten).uniq
      end

      # The complete set of mass-assignable block attributes, shared by the
      # standalone block form (Content::BlocksController) and the page builder
      # (PagesController -> nested page_blocks_attributes -> block_attributes).
      # Both controllers must build their permit list from this so a column like
      # `privacy` or `visible` cannot be editable in one surface and silently
      # dropped in the other.
      #
      # `type`, `identifier`, `privacy` and `visible` are listed explicitly
      # rather than trusted to the `extra_permitted_attributes` singleton chain:
      # a model's own `extra_permitted_attributes` override shadows the bare
      # singleton methods some concerns (Translatable) inject, so localized and
      # concern-added keys have historically fallen out of that chain (see
      # posts_controller.rb). `super` still carries `background_image_file` and
      # any future additions.
      def self.permitted_attributes(id: false, destroy: false)
        load_all_subclasses unless Rails.env.production?
        (
          super +
          %i[type identifier privacy visible] +
          localized_block_attributes +
          storext_keys
        ).uniq
      end

      def self.content_addable?(actor: nil) # rubocop:disable Lint/UnusedMethodArgument
        true
      end

      def block_name
        self.class.block_name
      end

      def to_s
        "#{block_name} - #{if persisted?
                             identifier.present? ? identifier : id.split('-').first
                           else
                             'new'
                           end}"
      end

      # Method to return the content used for cached search payloads
      def cached_content
        {
          id: id,
          type: type,
          content: block_content,
          translations: translated_content
        }
      end

      protected

      # Records a block points at by id are looked up on the block's own platform only.
      def platform_records(model_class)
        model_class.in_current_platform(platform)
      end

      # Define how to extract the main content from the block
      def block_content
        if respond_to?(:rich_text_content)
          rich_text_content&.body&.to_plain_text
        elsif respond_to?(:background_image_file)
          background_image_file.filename.to_s
        else
          ''
        end
      end

      # Extract translations if available
      def translated_content
        return {} unless respond_to?(:mobility_attributes)

        I18n.available_locales.each_with_object({}) do |locale, translations|
          translations[locale] = {}
          mobility_attributes.each do |attr|
            translations[locale][attr] = send("#{attr}_#{locale}")
          end
        end
      end
    end
  end
end
