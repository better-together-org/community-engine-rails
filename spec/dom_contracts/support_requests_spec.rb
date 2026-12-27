# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Support request DOM contract', :as_user, :support_platforms, type: :request do
  let(:locale) { I18n.default_locale }
  let(:me) { BetterTogether::User.find_by!(email: 'user@example.test').person }
  let(:support_request) { create(:better_together_support_request, platform: host, requester: me) }

  def page_dom
    Nokogiri::HTML(response.body)
  end

  it 'keeps stable ids on the help page' do
    get better_together.support_path(locale:)

    expect(page_dom.css('#support-hub #new-support-request-btn, #support-hub #my-support-requests-link').size).to eq(2)
    expect(page_dom.at_css('#nav-help-and-support')).to be_present
  end

  it 'keeps stable ids on the form, list and thread' do
    get better_together.new_support_request_path(locale:)
    expect(page_dom.at_css('#support-request-form #submit-support-request-btn')).to be_present
    %w[category subject].each do |field|
      expect(page_dom.at_css("label[for='support_request_#{field}']")).to be_present
      expect(page_dom.at_css("#support_request_#{field}")).to be_present
    end

    support_request
    get better_together.support_requests_path(locale:)
    expect(page_dom.at_css("#support-requests-list ##{ActionView::RecordIdentifier.dom_id(support_request)}")).to be_present

    get better_together.support_request_path(support_request, locale:)
    expect(page_dom.at_css('#support-thread')).to be_present
    expect(page_dom.at_css('#support-reply-form #send-support-reply-btn')).to be_present
    expect(page_dom.at_css('#close-support-request-btn')).to be_present
  end
end
