# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Public support DOM contract', :no_auth, :support_platforms, type: :request do
  let(:locale) { I18n.default_locale }
  let(:guest_request) do
    create(:better_together_support_request, platform: host, requester: nil, source: 'public', status: 'open',
                                             guest_name: 'Pat', guest_email: 'pat@example.test')
  end

  def page_dom
    Nokogiri::HTML(response.body)
  end

  def expect_ids(*selectors)
    selectors.each { |selector| expect(page_dom.at_css(selector)).to be_present, "missing #{selector}" }
  end

  it 'keeps stable ids on the form and the sent page' do
    get better_together.new_support_contact_path(locale:)
    expect_ids('#public-support-form #submit-public-support-btn', '#support-hub-link')
    %w[guest_name guest_email category subject].each do |field|
      expect_ids("label[for='support_request_#{field}']", "#support_request_#{field}")
    end

    get better_together.support_contact_sent_path(locale:)
    expect_ids('#support-contact-sent #support-hub-link')
  end

  it 'keeps stable ids on the private link pages' do
    token = guest_request.generate_token_for(:guest_access)

    get better_together.support_guest_request_path(token:, locale:)
    expect_ids('#support-thread', '#support-reply-form #send-support-reply-btn', '#close-support-request-btn')

    get better_together.support_guest_request_path(token: 'nope', locale:)
    expect_ids('#support-link-expired #ask-again-btn')
  end
end
