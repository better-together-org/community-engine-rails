# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sending a message over the API', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:other) { create(:better_together_user, :confirmed).person }
  let(:conversation) do
    create(:conversation, creator: user.person).tap do |record|
      record.participants << user.person unless record.participants.include?(user.person)
      record.participants << other
    end
  end
  let(:headers) { jsonapi_headers_for(user) }

  def jsonapi_headers_for(account)
    api_auth_headers(account, token: api_sign_in_and_get_token(account))
      .merge('Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json')
  end

  def send_message(content = 'Hello from the API', request_headers: headers)
    body = { data: { type: 'messages', attributes: { content: },
                     relationships: { conversation: { data: { type: 'conversations', id: conversation.id } } } } }
    post '/api/v1/messages', params: body.to_json, headers: request_headers
  end

  before { conversation }

  it 'creates the message from the signed-in person and returns it as plain text' do
    expect { send_message }.to change(conversation.messages, :count).by(1)

    expect(response).to have_http_status(:created), response.body
    expect(conversation.messages.order(:created_at).last.sender).to eq(user.person)
    attributes = JSON.parse(response.body).dig('data', 'attributes')
    expect(attributes['content_plain_text']).to eq('Hello from the API')
    expect(attributes).not_to have_key('content')
  end

  it 'notifies the other participants' do
    expect { send_message }
      .to have_enqueued_job(Noticed::EventJob)
  end

  it 'queues the notification only once the message is committed' do
    depth = -> { ActiveRecord::Base.connection.open_transactions }
    before_request = depth.call
    queued_at = nil
    allow(Noticed::EventJob).to receive(:set).and_wrap_original do |original, *args|
      queued_at = depth.call
      original.call(*args)
    end

    send_message

    expect(queued_at).to eq(before_request)
  end

  it 'does not offer sorting by the write-only content' do
    get '/api/v1/messages', params: { sort: 'content' }, headers: headers

    expect(response).to have_http_status(:bad_request), response.body
  end

  it 'refuses an empty message' do
    expect { send_message('') }.not_to change(BetterTogether::Message, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'refuses someone who is not in the conversation' do
    outsider = create(:better_together_user, :confirmed)
    outsider_headers = jsonapi_headers_for(outsider)

    expect { send_message(request_headers: outsider_headers) }.not_to change(BetterTogether::Message, :count)

    expect(response).not_to have_http_status(:created)
  end

  it 'refuses when another participant has blocked the sender' do
    create(:person_block, blocker: other, blocked: user.person)

    expect { send_message }.not_to change(BetterTogether::Message, :count)

    expect(response).not_to have_http_status(:created)
  end

  it 'limits how fast one person can send' do
    allow(BetterTogether::PerUserThrottling).to receive(:settings_for).and_return(limit: 1, period: 60)
    counts = Hash.new(0)
    allow(Rack::Attack.cache).to receive(:count) { |key, _| counts[key] += 1 }

    send_message
    expect { send_message }.not_to change(BetterTogether::Message, :count)

    expect(response).to have_http_status(:service_unavailable)
  end
end
