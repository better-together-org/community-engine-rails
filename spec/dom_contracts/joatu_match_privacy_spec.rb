# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Joatu match privacy DOM contract', :as_user, type: :request do
  let(:locale) { I18n.default_locale }
  let(:person) { BetterTogether::User.find_by(email: 'user@example.test').person }
  let(:category) { create(:better_together_joatu_category) }

  it 'keeps the privacy hint on both forms' do
    get better_together.new_joatu_offer_path(locale:)
    expect(parsed_response.css('#joatu-privacy-matching-hint').size).to eq(1)

    get better_together.new_joatu_request_path(locale:)
    expect(parsed_response.css('#joatu-privacy-matching-hint').size).to eq(1)
  end

  it 'lists only the matches the viewer can open, each with a stable id' do
    offer = create(:better_together_joatu_offer, creator: person, categories: [category])
    visible = create(:better_together_joatu_request, categories: [category], privacy: 'community')
    hidden = create(:better_together_joatu_request, categories: [category], privacy: 'private')

    get better_together.joatu_offer_path(offer, locale:)

    expect(parsed_response.css("#joatu-match-list #match_#{ActionView::RecordIdentifier.dom_id(visible)}").size).to eq(1)
    expect(response.body).not_to include(hidden.id)
  end

  it 'shows no names in a stored notification for a post the viewer cannot open' do
    offer = create(:better_together_joatu_offer, creator: person, categories: [category])
    hidden = create(:better_together_joatu_request, categories: [category], name: 'Unshared request name')
    BetterTogether::Joatu::MatchNotifier.with(offer:, request: hidden, record: offer).deliver(person)

    get better_together.notifications_path(locale:)

    expect(parsed_response.css('.joatu-match-summary').text).to include(
      I18n.t('better_together.joatu.matches.notification.not_visible')
    )
    expect(response.body).not_to include('Unshared request name')
  end

  it 'still renders the list when a matched post has been deleted' do
    offer = create(:better_together_joatu_offer, creator: person, categories: [category])
    request = create(:better_together_joatu_request, categories: [category], privacy: 'community')
    BetterTogether::Joatu::MatchNotifier.with(offer:, request:, record: offer).deliver(person)
    request.destroy!

    get better_together.notifications_path(locale:)

    expect(response).to have_http_status(:ok)
  end

  # The navbar dropdown caches fragments, which must not outlive the viewer's access.
  it 'never caches match notifications in the dropdown' do
    offer = create(:better_together_joatu_offer, creator: person, categories: [category])
    request = create(:better_together_joatu_request, categories: [category], privacy: 'community')
    BetterTogether::Joatu::MatchNotifier.with(offer:, request:, record: offer).deliver(person)
    helper = Class.new { include BetterTogether::NotificationsHelper }.new

    expect(helper.should_cache_notification?(person.notifications.last)).to be(false)
  end
end
