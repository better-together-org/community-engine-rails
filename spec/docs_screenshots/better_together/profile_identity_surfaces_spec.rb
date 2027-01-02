# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_identity_surfaces_spec.rb
# Event hosts have no capture: a person who is not public is left off the public event page.
RSpec.describe 'Documentation screenshots for pseudonyms on public pages', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public',
                       feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end
  end
  let!(:person) do
    host_platform
    find_or_create_test_user('identity-host@example.test', 'SecureTest123!@#', :user).person.tap do |member|
      member.update!(name: 'Robin Example')
    end
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
  end

  after do
    host_platform.reload.update!(privacy: 'public', feature_gate_rollouts: {})
    Current.platform = nil
  end

  def capture(name, annotated, selector, callout)
    BetterTogether::CapybaraScreenshotEngine.capture(
      "profile_identity_#{name}_#{annotated ? 'annotated' : 'plain'}",
      device: :both, callouts: annotated ? [callout.merge(id: name, selector:)] : [],
      metadata: { locale:, role: 'guest', feature_set: 'profile_visibility', flow: 'profile_identity',
                  source_spec: self.class.metadata[:file_path] }
    ) do
      show_signed_out(yield, selector)
    end
  end

  def show_signed_out(path, selector) # rubocop:disable Metrics/AbcSize
    visit better_together.new_user_session_path(locale:)
    expect(page).to have_field('user[email]', wait: 15)
    visit path
    expect(page).to have_css(selector, wait: 15)
    sleep 1
    execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
    sleep 1
    expect(page).to have_no_text('Robin Example')
  end

  [true, false].each do |annotated|
    variant = annotated ? 'annotated' : 'plain'

    it "captures an offer, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      offer = create(:better_together_joatu_offer, name: 'Spare seedlings', privacy: 'public', creator: person)
      capture('offer', annotated, 'main .mention',
              title: 'Who offers', bullets: ['A pseudonym and generated picture.']) do
        better_together.joatu_offer_path(offer, locale:)
      end
    end

    it "captures a request, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      record = create(:better_together_joatu_request, name: 'Looking for pots', privacy: 'public', creator: person)
      capture('request', annotated, 'main .mention',
              title: 'Who asks', bullets: ['A pseudonym and generated picture.']) do
        better_together.joatu_request_path(record, locale:)
      end
    end

    it "captures publication credits after opting out, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      publication = create(:better_together_publication, title: 'Field Notes')
      BetterTogether::Authorship.create!(authorable: publication, author: person, role: 'editor')
      person.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
      capture('publication_credits', annotated, 'dl.credits',
              title: 'Credit opt-out', bullets: ['Editors are named unless they opt out.']) do
        better_together.publication_path(publication, locale:)
      end
    end
  end
end
