# frozen_string_literal: true

require 'rails_helper'

# Signed-in calls made from the API reference, the way a developer makes them.
RSpec.describe 'API reference signed-in calls', :js, :no_auth, retry: 0 do
  let(:password) { 'SecureTest123!@#' }
  let(:user) { create(:better_together_user, :confirmed, password:) }

  def operation(tag, operation_id)
    find("#operations-#{tag}-#{operation_id}", wait: 15)
  end

  # Opens an operation, optionally fills its body, and sends the request.
  def call(tag, operation_id, body: nil)
    operation(tag, operation_id).find('.opblock-summary-control').click
    within("#operations-#{tag}-#{operation_id}") do
      click_button 'Try it out'
      find('textarea.body-param__text').set(body.to_json) if body
      click_button 'Execute'
      find('.live-responses-table tbody .response-col_status', wait: 15)
    end
  end

  def status_of(tag, operation_id)
    find("#operations-#{tag}-#{operation_id} .live-responses-table tbody .response-col_status").text[/\d{3}/]
  end

  it 'DOC-2 signs in, authorizes with the token and reads your own profile' do
    visit '/api/docs'
    call('Authentication', 'post_api_auth_sign_in', body: { user: { email: user.email, password: } })
    token = find('#operations-Authentication-post_api_auth_sign_in .live-responses-table')
            .text[/authorization: Bearer (\S+)/, 1]
    expect(token).to be_present

    find('.auth-wrapper .btn.authorize').click
    within('.dialog-ux .auth-container', text: 'bearer_auth') do
      find('input[type="text"]').set(token)
      find('button.modal-btn.authorize').click
    end
    find('.dialog-ux .close-modal').click

    call('People', 'me_people')
    expect(status_of('People', 'me_people')).to eq('200')
  end

  it 'DOC-2 authorizes through OAuth and reads your own profile' do
    # The test server is plain HTTP; live platforms are HTTPS, which this rule requires.
    allow(Doorkeeper.config).to receive(:force_ssl_in_redirect_uri).and_return(false)
    visit '/api/docs'
    redirect = "#{page.server_url}/api/docs/assets/oauth2-redirect.html"
    application = create(:better_together_oauth_application, owner: user.person, redirect_uri: redirect,
                                                             scopes: 'read')
    capybara_sign_in_user(user.email, password)
    visit '/api/docs'
    operation('People', 'me_people')

    find('.auth-wrapper .btn.authorize').click
    consent = window_opened_by do
      within('.dialog-ux .auth-container', text: 'authorizationCode') do
        find('input#client_id').set(application.uid)
        find('input#client_secret').set(application.plaintext_secret)
        find('input#read-authorizationCode-checkbox-oauth2', visible: :all).check(allow_label_click: true)
        find('button.modal-btn.authorize').click
      end
    end
    within_window(consent) { click_button 'Authorize', match: :first }
    expect(page).to have_css('.dialog-ux .auth-btn-wrapper button', text: 'Logout', wait: 20)
    find('.dialog-ux .close-modal').click

    call('People', 'me_people')
    expect(status_of('People', 'me_people')).to eq('200')
  end

  it 'DOC-2 returns the code to an application on another origin' do
    allow(Doorkeeper.config).to receive(:force_ssl_in_redirect_uri).and_return(false)
    visit '/api/docs'
    # The same test server under its other name, which the browser treats as another origin.
    other = URI(page.server_url)
    other.host = other.host == 'localhost' ? '127.0.0.1' : 'localhost'
    redirect = "#{other}/api/docs/assets/oauth2-redirect.html"
    application = create(:better_together_oauth_application, owner: user.person, redirect_uri: redirect, scopes: 'read')
    capybara_sign_in_user(user.email, password)

    visit "/api/oauth/authorize?#{{ client_id: application.uid, redirect_uri: redirect, response_type: 'code',
                                    scope: 'read', code_challenge: 'a' * 43, code_challenge_method: 'S256' }.to_query}"
    click_button 'Authorize', match: :first

    expect(page).to have_current_path(/\A#{Regexp.escape(redirect)}\?code=/, url: true, wait: 10)
  end

  it 'DOC-2 links to a single operation' do
    visit '/api/docs#/People/me_people'

    expect(page).to have_css('#operations-People-me_people.is-open', wait: 15)
  end
end
