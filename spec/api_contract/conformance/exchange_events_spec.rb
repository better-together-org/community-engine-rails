# frozen_string_literal: true

require 'rails_helper'

# One real successful read per documented conversation, event, exchange and notification operation.
RSpec.describe 'API contract conformance, exchange and events', :skip_host_setup, type: :request do
  let(:user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:person) { user.person }
  let(:headers) { api_auth_headers(user) }

  before { configure_host_platform }

  def expect_readable(name, record) # rubocop:disable Metrics/AbcSize
    get "/api/v1/#{name}", headers: headers
    expect(response).to have_http_status(:ok), response.body
    expect(JSON.parse(response.body)['data']).not_to be_empty
    get "/api/v1/#{name}/#{record.id}", headers: headers
    expect(response).to have_http_status(:ok), response.body
  end

  it 'DOC-3 lists and shows conversations and messages as documented' do
    conversation = create('better_together/conversation', creator: person)

    expect_readable('conversations', conversation)
    expect_readable('messages', conversation.messages.first)
  end

  it 'DOC-3 lists and shows events as documented' do
    expect_readable('events', create(:better_together_event, creator: person, privacy: 'public'))
  end

  it 'DOC-3 lists and shows offers, requests and agreements as documented' do
    offer = create('better_together/joatu/offer', creator: person)
    request_record = create('better_together/joatu/request', creator: person)
    agreement = create('better_together/joatu/agreement', offer:, request: request_record)

    expect_readable('joatu_offers', offer)
    expect_readable('joatu_requests', request_record)
    expect_readable('joatu_agreements', agreement)
  end

  it 'DOC-3 lists and shows notifications as documented' do
    expect_readable('notifications', create(:noticed_notification, recipient: person))
  end
end
