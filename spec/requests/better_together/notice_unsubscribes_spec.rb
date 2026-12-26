# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Notice unsubscribe links', :no_auth, :notices do
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:person) { notice_member(platform).person }
  let(:token) { BetterTogether::NoticeUnsubscribeToken.generate(person:, kind: 'security', platform:) }
  let(:locale) { I18n.default_locale }

  it 'AC-N5 accepts a one-click POST with no session or CSRF token', :aggregate_failures do
    ActionController::Base.allow_forgery_protection = true
    post better_together.notice_unsubscribe_path(token:, locale:), params: { 'List-Unsubscribe' => 'One-Click' }

    expect(response).to have_http_status(:ok)
    expect(person.reload.notify_on_security).to be(false)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  it 'changes nothing on GET and keeps the link out of referrers', :aggregate_failures do
    get better_together.notice_unsubscribe_path(token:, locale:)

    expect(response).to have_http_status(:ok)
    expect(response.headers['Referrer-Policy']).to eq('no-referrer')
    expect(person.reload.notify_on_security).to be(true)
  end

  it 'opts out even when the person record fails an unrelated validation' do
    person.update_columns(preferences: person.preferences.merge('color_mode' => 'sepia'))
    expect(person.reload).not_to be_valid

    post better_together.notice_unsubscribe_path(token:, locale:)

    expect(person.reload.notify_on_security).to be(false)
  end

  it 'works on a private platform' do
    platform.update!(privacy: 'private')

    post better_together.notice_unsubscribe_path(token:, locale:)

    expect(person.reload.notify_on_security).to be(false)
  end

  it 'refuses a token issued for another platform', :aggregate_failures do
    other = create(:better_together_platform)
    foreign = BetterTogether::NoticeUnsubscribeToken.generate(person:, kind: 'security', platform: other)

    post better_together.notice_unsubscribe_path(token: foreign, locale:)

    expect(response).to have_http_status(:not_found)
    expect(person.reload.notify_on_security).to be(true)
  end
end
