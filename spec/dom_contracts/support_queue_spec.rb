# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Support queue DOM contract', :as_platform_manager, :support_platforms, type: :request do
  let(:locale) { I18n.default_locale }
  let(:support_request) { create(:better_together_support_request, platform: host, requester: member.person) }

  def page_dom
    Nokogiri::HTML(response.body)
  end

  it 'keeps stable ids on the queue' do
    support_request
    get better_together.support_queue_path(locale:)

    expect(page_dom.at_css('#support-queue-filters #filter-support-queue-btn')).to be_present
    expect(page_dom.at_css("#support-queue-list ##{ActionView::RecordIdentifier.dom_id(support_request)}")).to be_present
  end

  it 'keeps stable ids on the staff view' do
    get better_together.support_queue_item_path(support_request, locale:)

    %w[#support-queue-link #support-reply-form #support-note-form #claim-support-request-btn
       #support-request-manage-form #update-support-request-btn].each do |selector|
      expect(page_dom.at_css(selector)).to be_present, "missing #{selector}"
    end
  end
end
