# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'better_together/content/blocks/fields/_block.html.erb' do
  helper BetterTogether::Content::BlocksHelper
  helper BetterTogether::TranslatableFieldsHelper

  let(:scope) { 'page[page_blocks_attributes][0][block_attributes]' }
  let(:temp_id) { 'block-contract-spec' }
  let(:base_storext_keys) { BetterTogether::Content::Block.storext_definitions.keys.map(&:to_s) }
  let(:internal_nonlocalized_fields) do
    {
      'BetterTogether::Content::Html' => %w[html_content],
      # active_source is derived from the markdown_source_type radio choice via
      # the sync_active_source before_save callback — never submitted directly.
      'BetterTogether::Content::Markdown' => %w[active_source],
      # Inherited from ResourceBlockAttributes but unused: the block renders a single
      # navigation area, with no collection, paging, or "view all" link to configure.
      'BetterTogether::Content::NavigationAreaBlock' => %w[display_style item_limit resource_ids
                                                           community_scope_id show_view_more_link]
    }.freeze
  end
  let(:internal_localized_fields) do
    { 'BetterTogether::Content::NavigationAreaBlock' => %w[view_more_url],
      # Renders only a style element, so it cannot be a page tab (Block#tab_capable?).
      'BetterTogether::Content::Css' => %w[tab_label] }.freeze
  end

  before do
    BetterTogether::Content::Block.load_all_subclasses
    view.define_singleton_method(:current_person) { nil }
    view.define_singleton_method(:pundit_user) { nil }
    view.define_singleton_method(:policy_scope) do |_scope|
      BetterTogether::Community.none
    end
    view.main_app.define_singleton_method(:rails_direct_uploads_url) do
      '/rails/active_storage/direct_uploads'
    end
    view.main_app.define_singleton_method(:rails_service_blob_url) do |*_args, **_options|
      '/rails/active_storage/blobs/test'
    end
    allow(BetterTogether::Upload).to receive(:with_creator).and_return([])
    allow(BetterTogether::Engine.routes.url_helpers).to receive(:ai_translate_path).and_return('/ai/translate')
  end

  def build_block_for(klass)
    klass.new
  end

  def expected_localized_attributes_for(klass)
    return [] unless klass.respond_to?(:mobility_attributes)

    klass.mobility_attributes.map(&:to_s) - internal_localized_fields.fetch(klass.name, [])
  end

  def expected_nonlocalized_attributes_for(klass)
    (attachment_names_for(klass) + storext_keys_for(klass)).uniq.sort - internal_nonlocalized_fields.fetch(klass.name, [])
  end

  def attachment_names_for(klass)
    klass.reflect_on_all_attachments.map { |attachment| attachment.name.to_s } - %w[background_image_file]
  end

  def storext_keys_for(klass)
    klass.storext_definitions.keys.map(&:to_s) - base_storext_keys
  end

  it 'renders every addable block editor and surfaces translated and non-translated block attributes' do
    BetterTogether::Content::Block.descendants.select(&:content_addable?).sort_by(&:name).each do |klass|
      block = build_block_for(klass)

      render partial: 'better_together/content/blocks/fields/block',
             locals: { block:, scope:, temp_id: }

      page = Capybara.string(rendered)

      expected_localized_attributes_for(klass).each do |attribute|
        I18n.available_locales.each do |locale|
          translated_field_error = "#{klass.name} is missing translated field #{attribute}_#{locale}"
          expect(page).to have_css(%([name="#{scope}[#{attribute}_#{locale}]"]), visible: :all), translated_field_error
        end
      end

      expected_nonlocalized_attributes_for(klass).each do |attribute|
        nontranslated_field_error = "#{klass.name} is missing non-translated field #{attribute}"
        expect(page).to have_css(%([name="#{scope}[#{attribute}]"]), visible: :all), nontranslated_field_error
      end
    end
  end

  describe 'identifier + privacy fields' do
    let(:block) { BetterTogether::Content::Html.new }

    before do
      BetterTogether::Content::Block.load_all_subclasses
      render partial: 'better_together/content/blocks/fields/block', locals: { block:, scope:, temp_id: }
    end

    it 'renders both the identifier and privacy inputs the controllers permit' do
      page = Capybara.string(rendered)

      expect(page).to have_css(%([name="#{scope}[identifier]"]), visible: :all)
      expect(page).to have_css(%(select[name="#{scope}[privacy]"]), visible: :all)
    end

    it 'offers every privacy level (ceiling is applied via disabled options, not removal)' do
      page = Capybara.string(rendered)
      select = page.find(%(select[name="#{scope}[privacy]"]), visible: :all)

      expect(select).to have_css('option[value="private"]', visible: :all)
      expect(select).to have_css('option[value="community"]', visible: :all)
      expect(select).to have_css('option[value="public"]', visible: :all)
    end
  end
end
