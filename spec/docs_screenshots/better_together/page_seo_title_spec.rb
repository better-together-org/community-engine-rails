# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for the page search title', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public', requires_invitation: false, allow_membership_requests: false)
    end
  end
  let(:page_record) do
    create(:better_together_page, title: 'Mission', seo_title: 'Mission | About Us', platform: host_platform,
                                  slug: "seo-title-docs-#{SecureRandom.hex(3)}")
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    page_record
  end

  after { Current.platform = nil }

  it 'captures the field on the page form' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'page_seo_title_field',
      device: :both,
      metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'page_seo_title',
                  flow: 'page_seo_title_field', source_spec: self.class.metadata[:file_path] },
      callouts: [{ id: 'seo_title', selector: '#page-seo-title-field', title: 'Search and browser title',
                   bullets: ['Optional. Replaces the page title in the browser tab and link previews.'] }],
      narrative: {
        title: 'Page form: search and browser title',
        audience: %w[content_editor],
        journey_step: 'As an editor, I give a short page title a fuller one for search results.',
        callouts: [{ id: 'seo_title', title: 'Search and browser title',
                     description: 'Left blank, the page title is used.' }],
        accessibility_notes: 'Each language input has its own label and hint.'
      }
    ) do
      capybara_login_as_platform_manager
      visit better_together.edit_page_path(page_record, locale: I18n.default_locale)
      expect(page).to have_css('#page-seo-title-field input', visible: :all, wait: 10)
      scroll_to(find('#page-seo-title-field'), align: :center)
      sleep 0.5
    end
  end

  it 'captures the unannotated field' do
    BetterTogether::CapybaraScreenshotEngine.capture(
      'page_seo_title_field_plain',
      device: :both,
      metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'page_seo_title',
                  flow: 'page_seo_title_field_plain', source_spec: self.class.metadata[:file_path] }
    ) do
      capybara_login_as_platform_manager
      visit better_together.edit_page_path(page_record, locale: I18n.default_locale)
      expect(page).to have_css('#page-seo-title-field input', visible: :all, wait: 10)
      scroll_to(find('#page-seo-title-field'), align: :center)
      sleep 0.5
    end
  end
end
