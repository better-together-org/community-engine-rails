# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'better_together/content/blocks/fields/_image.html.erb' do
  helper BetterTogether::Content::BlocksHelper
  helper BetterTogether::TranslatableFieldsHelper

  let(:scope) { 'page[page_blocks_attributes][0][block_attributes]' }
  let(:block) { create(:better_together_content_image) }

  before do
    view.define_singleton_method(:current_person) { nil }
    view.main_app.define_singleton_method(:rails_direct_uploads_url) { '/rails/active_storage/direct_uploads' }
    allow(BetterTogether::Engine.routes.url_helpers).to receive(:ai_translate_path).and_return('/ai/translate')
  end

  it 'offers a translatable link field with its own hook and help text' do
    render partial: 'better_together/content/blocks/fields/image', locals: { block:, scope: }

    expect(rendered).to have_css('.image-link-url-field')
    expect(rendered).to have_css(".image-link-url-field input[name='#{scope}[link_url_en]']")
    expect(rendered).to include(I18n.t('better_together.content.blocks.fields.image.link_url_help'))
  end
end
