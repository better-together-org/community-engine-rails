# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/contribution_fields_spec.rb'
# CONTRIBUTION_SHOTS_SUFFIX=_before captures the same pages on a branch without the change.
RSpec.describe 'Documentation screenshots for contributor fields', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  let(:locale) { I18n.default_locale }
  let(:suffix) { ENV.fetch('CONTRIBUTION_SHOTS_SUFFIX', '') }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(host_url: 'http://www.example.com') }
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after { Current.platform = nil }

  def capture_metadata
    { locale:, role: 'platform_manager', feature_set: 'content_credits', flow: 'credit_contributor',
      source_spec: self.class.metadata[:file_path] }
  end

  def capture_narrative(bullet)
    { title: 'Contributor fields', audience: %w[content_editor], journey_step: 'Credit a contributor',
      callouts: [{ id: 'contributors', title: 'Contributor', description: bullet }],
      accessibility_notes: 'Every field has a visible label.' }
  end

  # Each form is captured twice: annotated, then plain.
  def capture_form(name, path)
    bullet = 'Search for a person, choose a role and, if useful, the pages.'
    callouts = [{ id: 'contributors', selector: '.contribution-entry', title: 'Contributor', bullets: [bullet] }]
    { '' => callouts, '_plain' => [] }.each do |variant, shown|
      BetterTogether::CapybaraScreenshotEngine.capture(
        "#{name}#{suffix}#{variant}", device: :both, metadata: capture_metadata,
                                      callouts: shown, narrative: capture_narrative(bullet)
      ) { show_form(path) }
    end
  end

  def show_form(path)
    capybara_login_as_platform_manager
    visit path
    expect(page).to have_css('.contribution-entry .ss-main')
    page.execute_script("document.querySelector('.contribution-entry').scrollIntoView({block: 'center', behavior: 'instant'})")
  end

  it 'captures the post form' do # rubocop:disable RSpec/NoExpectationExample
    post_record = create(:better_together_post, platform: host_platform, title: 'Autumn newsletter',
                                                author: create(:better_together_person, name: 'Morgan Reid'))
    capture_form('contribution_fields_post', better_together.edit_post_path(post_record, locale:))
  end

  it 'captures the page form' do # rubocop:disable RSpec/NoExpectationExample
    page_record = create(:better_together_page, title: 'Field guide')
    BetterTogether::Authorship.create!(authorable: page_record, author: create(:better_together_person, name: 'Alex Byrne'))
    capture_form('contribution_fields_page', better_together.edit_page_path(page_record, locale:))
  end
end
