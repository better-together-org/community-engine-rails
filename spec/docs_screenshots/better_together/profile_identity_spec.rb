# frozen_string_literal: true

require 'rails_helper'

# Capture: RUN_DOCS_SCREENSHOTS=1 bin/dc-run bundle exec prspec spec/docs_screenshots/better_together/profile_identity_spec.rb
RSpec.describe 'Documentation screenshots for profile identity', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot, :js, :skip_host_setup, retry: 0, type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  let(:host_platform) do
    configure_host_platform.tap do |platform|
      platform.update!(privacy: 'public',
                       feature_gate_rollouts: { 'profile_visibility' => 'stable', 'public_profiles' => 'stable' })
    end
  end
  let!(:member) do
    host_platform
    find_or_create_test_user('identity-member@example.test', 'SecureTest123!@#', :user)
  end
  let!(:other_member) do
    find_or_create_test_user('identity-reader@example.test', 'SecureTest123!@#', :user).tap do |user|
      create(:better_together_person_community_membership, member: user.person, joinable: host_platform.community,
                                                           status: 'active')
    end
  end
  let(:post_record) do
    create(:better_together_post, title: 'Community garden update', privacy: 'public', published_at: 1.day.ago,
                                  creator: member.person, author: member.person)
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    member.person.update!(name: 'Robin Example')
    create(:comment, commentable: post_record, creator: member.person, content: 'Seedlings are ready this week.')
  end

  after do
    host_platform.reload.update!(privacy: 'public', feature_gate_rollouts: {})
    Current.platform = nil
  end

  def capture(name, annotated, callout, &)
    BetterTogether::CapybaraScreenshotEngine.capture(
      "profile_identity_#{name}_#{annotated ? 'annotated' : 'plain'}",
      device: :both, callouts: annotated ? [callout] : [],
      metadata: { locale:, role: 'user', feature_set: 'profile_visibility', flow: 'profile_identity',
                  source_spec: self.class.metadata[:file_path] }, &
    )
  end

  def scroll_to(selector)
    expect(page).to have_css(selector, wait: 15)
    sleep 1
    execute_script("document.querySelector('#{selector}').scrollIntoView({block: 'center', behavior: 'instant'})")
    sleep 1
  end

  def visit_post_signed_out
    visit better_together.new_user_session_path(locale:)
    expect(page).to have_field('user[email]', wait: 15)
    visit better_together.post_path(post_record, locale:)
    scroll_to('.comment')
  end

  [true, false].each do |annotated|
    variant = annotated ? 'annotated' : 'plain'

    it "captures the name settings, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      callout = { id: 'identity', selector: '#profile-identity-pseudonym', title: 'Your pseudonym',
                  bullets: ['What people who are not signed in see until you choose to be named.'] }
      capture('settings', annotated, callout) do
        capybara_sign_in_user('identity-member@example.test', 'SecureTest123!@#')
        visit "#{better_together.settings_path(locale:)}#privacy"
        expect(page).to have_css('#privacy.show.active #profile-identity-form', wait: 15)
        scroll_to('#profile-identity-pseudonym')
      end
    end

    it "captures a comment and byline as a signed-out visitor, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      callout = { id: 'comment', selector: '.comment .mention', title: 'Pseudonym',
                  bullets: ['No name, picture or profile link.'] }
      capture('visitor_comment', annotated, callout) { visit_post_signed_out }
    end

    it "captures a byline after opting out of credits, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      member.person.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
      callout = { id: 'byline', selector: '.authors-list .mention', title: 'Credit opt-out',
                  bullets: ['Authors are named unless they opt out; then visitors see the pseudonym.'] }
      capture('visitor_byline_opted_out', annotated, callout) do
        visit_post_signed_out
        scroll_to('.authors-list')
      end
    end

    it "captures the same comment as a member, #{variant}" do # rubocop:disable RSpec/NoExpectationExample
      callout = { id: 'comment', selector: '.comment .mention', title: 'Members see names',
                  bullets: ['Signed-in members of the platform see who posted.'] }
      capture('member_comment', annotated, callout) do
        capybara_sign_in_user(other_member.email, 'SecureTest123!@#')
        visit better_together.post_path(post_record, locale:)
        scroll_to('.comment')
      end
    end
  end
end
