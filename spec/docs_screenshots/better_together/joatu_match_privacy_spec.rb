# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Documentation screenshots for Joatu match privacy',
               :docs_screenshot,
               :js,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  let(:locale) { I18n.default_locale }
  # Set DOCS_SCREENSHOT_SUFFIX=_before when capturing the previous views for comparison.
  let(:suffix) { ENV.fetch('DOCS_SCREENSHOT_SUFFIX', '') }
  let(:member) { find_or_create_test_user('user@example.test', 'SecureTest123!@#') }
  let(:category) { create(:better_together_joatu_category) }

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    member
  end

  it 'captures the matching hint on the new offer form' do # rubocop:disable RSpec/NoExpectationExample
    capture('joatu_offer_form_privacy_hint', '#joatu-privacy-matching-hint', 'Private posts and matching') do
      visit better_together.new_joatu_offer_path(locale:)
    end
  end

  it 'captures the matching hint on the new request form' do # rubocop:disable RSpec/NoExpectationExample
    capture('joatu_request_form_privacy_hint', '#joatu-privacy-matching-hint', 'Private posts and matching') do
      visit better_together.new_joatu_request_path(locale:)
    end
  end

  it 'captures the match list and match notifications', skip: ENV['DOCS_SCREENSHOT_SUFFIX'].present? do # rubocop:disable RSpec/NoExpectationExample
    offer = create(:better_together_joatu_offer, creator: member.person, categories: [category],
                                                 name: 'Lend a ladder', privacy: 'private')
    visible = create(:better_together_joatu_request, categories: [category], name: 'Ladder for a weekend',
                                                     privacy: 'community')
    hidden = create(:better_together_joatu_request, categories: [category], name: 'Hidden request')
    [visible, hidden].each do |request|
      BetterTogether::Joatu::MatchNotifier.with(offer:, request:, record: offer).deliver(member.person)
    end

    capture('joatu_match_list', '#joatu-match-list', 'Only matches the viewer can open') do
      visit better_together.joatu_offer_path(offer, locale:)
    end
    capture('joatu_match_notifications', '.joatu-match-summary', 'No names for a post the viewer cannot open') do
      visit better_together.notifications_path(locale:)
    end
  end

  private

  # Annotated and plain captures; previous views are captured plain only.
  def capture(name, selector, title, &)
    return shoot("#{name}#{suffix}", name, 'form', [], &) unless suffix.empty?

    shoot(name, name, selector, [{ selector:, title:, bullets: [] }], &)
    shoot("#{name}_plain", name, selector, [], &)
  end

  def shoot(file, flow, target, callouts)
    BetterTogether::CapybaraScreenshotEngine.capture(
      file,
      device: :both,
      metadata: { locale:, role: 'member', feature_set: 'joatu_match_privacy', flow:,
                  source_spec: self.class.metadata[:file_path] },
      callouts:
    ) do
      capybara_login_as_user
      yield
      find(target, match: :first, wait: 10).scroll_to(:center)
    end
  end
end
