# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c "RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/profile_contribution_tabs_spec.rb"
RSpec.describe 'Documentation screenshots for profile contribution tabs', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let!(:host_platform) { configure_host_platform.tap { |platform| platform.update!(privacy: 'public') } }
  let(:records) { build_published_issue }
  let(:post_record) { create(:better_together_post, title: 'Spring walk', privacy: 'public', published_at: 1.day.ago) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    BetterTogether::Authorship.create!(authorable: post_record, author: records[:writer], role: 'editor')
  end

  after { Current.platform = nil }

  def open_profile
    visit better_together.person_path(records[:writer], locale: I18n.default_locale)
    find('#contributions-tab').click
    expect(page).to have_css('#contributions.show .profile-contribution-tabs')
    page.execute_script("document.getElementById('contributions').classList.remove('fade')")
    page.execute_script("document.querySelector('.profile-contribution-tabs').scrollIntoView({block: 'center'})")
  end

  it 'captures the tabs' do # rubocop:disable RSpec/NoExpectationExample
    metadata = { locale: I18n.default_locale, role: 'visitor', feature_set: 'profile_contribution_tabs',
                 flow: 'contribution_tabs', source_spec: self.class.metadata[:file_path] }
    text = 'Each kind of contribution has its own tab, named with its count.'
    BetterTogether::CapybaraScreenshotEngine.capture(
      'profile_contribution_tabs', device: :both, metadata:,
                                   callouts: [{ id: 'tabs', selector: '.profile-contribution-tabs', title: 'Contribution tabs',
                                                bullets: [text] }],
                                   narrative: { title: 'Contribution tabs', audience: %w[organizer developer], journey_step: text,
                                                callouts: [{ id: 'tabs', title: 'Contribution tabs', description: text }],
                                                accessibility_notes: 'A labelled tab list with one selected tab.' }
    ) { open_profile }
    BetterTogether::CapybaraScreenshotEngine.capture('profile_contribution_tabs_plain', device: :both, metadata:) { open_profile }
  end

  it 'switches panes and has no accessibility violations', :aggregate_failures do
    open_profile
    find('#contribution-posts-tab').click

    expect(page).to have_css('#contribution-posts.show', text: 'Spring walk')
    expect(page).to be_axe_clean.within('#contributions').according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa)
  end
end
