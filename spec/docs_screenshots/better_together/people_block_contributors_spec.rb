# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec rspec spec/docs_screenshots/better_together/people_block_contributors_spec.rb'
RSpec.describe 'Documentation screenshots for the contributor listing', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(privacy: 'public', host_url: 'http://www.example.com') }
  end
  let(:issue) { create(:better_together_page, title: 'Spring newsletter', privacy: 'public', published_at: 1.day.ago) }
  let(:index) do
    create(:better_together_page, title: 'Contributors', privacy: 'public', published_at: 1.day.ago).tap do |page|
      block = BetterTogether::Content::PeopleBlock.create!(privacy: 'public', people_filter: 'contributors', people_order: 'name')
      page.page_blocks.create!(block:)
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    ['Morgan Reid', 'Alex Byrne', 'Sam Okafor'].each do |name|
      person = create(:better_together_person, privacy: 'public', name:)
      BetterTogether::Authorship.create!(author: person, authorable: issue, role: 'author')
    end
  end

  after { Current.platform = nil }

  it 'captures the listing' do # rubocop:disable RSpec/NoExpectationExample
    bullet = 'Only people credited on pages you can open, in name order.'
    BetterTogether::CapybaraScreenshotEngine.capture(
      'people_block_contributors',
      device: :both,
      metadata: { locale:, role: 'guest', feature_set: 'people_block', flow: 'contributor_listing',
                  source_spec: self.class.metadata[:file_path] },
      callouts: [{ id: 'listing', selector: '.people-block-collection', title: 'Contributor listing', bullets: [bullet] }],
      narrative: { title: 'Contributor listing', audience: %w[community_member platform_organizer],
                   journey_step: 'Find a contributor',
                   callouts: [{ id: 'listing', title: 'Contributor listing', description: bullet }],
                   accessibility_notes: 'Each card links to the profile by the person\'s name.' }
    ) do
      visit "/#{locale}/#{index.slug}"
      expect(page).to have_css('.people-block-collection', text: 'Alex Byrne')
    end
  end
end
