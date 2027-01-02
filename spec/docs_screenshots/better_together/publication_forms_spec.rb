# frozen_string_literal: true

require 'rails_helper'

# Capture command (run from repo root):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/publication_forms_spec.rb'
RSpec.describe 'Documentation screenshots for publication forms', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap { |platform| platform.update!(host_url: 'http://www.example.com') }
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    build_published_issue(platform: host_platform)
  end

  after { Current.platform = nil }

  def sign_in_manager
    capybara_login_as_platform_manager
    person = BetterTogether::User.find_by!(email: 'manager@example.test').person
    grant_content_publishing_agreement(person)
    publication = BetterTogether::Publication.find_by!(identifier: 'field-notes')
    # The private-file offer is shown to whoever added the file.
    upload = BetterTogether::PublicationIssue.find_by!(number: 2).upload
    BetterTogether::Upload.where(id: upload.id).update_all(creator_id: person.id, privacy: 'private')
    return if person.person_community_memberships.exists?(joinable: publication.community)

    make_content_manager(person, publication)
  end

  # Each page is captured twice: annotated, then plain.
  # rubocop:disable-next Metrics/ParameterLists
  def capture_form(name, path, selector, note, title:, mark: selector, &after_visit)
    narrative = { title:, audience: %w[content_editor], journey_step: 'Add an issue',
                  callouts: [{ id: name, title:, description: note }], accessibility_notes: 'Every field has a visible label.' }
    metadata = { locale:, role: 'platform_manager', feature_set: 'publications', flow: 'manage_issue',
                 source_spec: self.class.metadata[:file_path] }
    callouts = [{ id: name, selector: mark, title:, bullets: [note] }]

    { '' => callouts, '_plain' => [] }.each do |variant, shown|
      BetterTogether::CapybaraScreenshotEngine.capture("#{name}#{variant}", device: :both, metadata:,
                                                                            callouts: shown, narrative:) do
        sign_in_manager
        visit path
        expect(page).to have_css(selector)
        after_visit&.call
      end
    end
  end

  def scroll_to_css(selector)
    page.execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'start', behavior: 'instant'})")
    page.execute_script("window.scrollBy({top: -80, behavior: 'instant'})")
  end

  it 'captures the publication form' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_new', better_together.new_publication_path(locale:), '#publication_community_id',
                 'A publication belongs to a community.', title: 'Community')
  end

  it 'captures the volume form' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_volume', better_together.new_publication_volume_path('field-notes', locale:),
                 '#publication_volume_number', 'The next number is filled in.', title: 'Volume number') do
      expect(page).to have_field('publication_volume_number', with: '5')
    end
  end

  it 'captures the issue form' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_issue', better_together.new_publication_issue_path('field-notes', 4, locale:),
                 '.publication-issue-file', 'Choose a file already added, or add a PDF.', title: 'Issue file') do
      scroll_to_css('.publication-issue-file')
    end
  end

  it 'captures the contents rows' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_contents', better_together.edit_publication_issue_path('field-notes', 4, 2, locale:),
                 '.publication-article-row', 'Each article with its pages and contributors.', title: 'Contents') do
      scroll_to_css('.publication-contents-rows')
    end
  end

  it 'captures the refusal of an incomplete issue' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_errors', better_together.new_publication_issue_path('field-notes', 4, locale:),
                 'form', 'What is wrong is listed, and what was typed stays.', mark: '#form_errors', title: 'Refused issue') do
      fill_in 'publication_issue_number', with: 2
      first('.publication-form-actions input[type=submit]').click
      expect(page).to have_css('#form_errors', wait: 30)
      scroll_to_css('#form_errors')
    end
  end

  it 'captures the offer to make a file public' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_form_private_file',
                 better_together.edit_publication_issue_path('field-notes', 4, 2, locale:),
                 '.publication-make-file-public', 'Unticked unless the editor chooses it.', title: 'Make the file public') do
      scroll_to_css('.publication-issue-file')
    end
  end

  it 'captures the management links' do # rubocop:disable RSpec/NoExpectationExample
    capture_form('publication_manage_links', better_together.publication_path('field-notes', locale:),
                 '.publication-actions', 'Shown to those who manage the publication.', title: 'Management links')
  end
end
