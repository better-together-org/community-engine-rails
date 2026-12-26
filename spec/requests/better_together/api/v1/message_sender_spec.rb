# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Who an API message is from', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:other) { create(:better_together_user, :confirmed).person }
  let(:conversation) do
    create(:conversation, creator: user.person).tap do |record|
      record.participants << user.person unless record.participants.include?(user.person)
      record.participants << other
    end
  end
  let(:headers) do
    api_auth_headers(user, token: api_sign_in_and_get_token(user))
      .merge('Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json')
  end

  it 'refuses a sender chosen by the client' do
    body = { data: { type: 'messages', relationships: {
      conversation: { data: { type: 'conversations', id: conversation.id } },
      sender: { data: { type: 'people', id: other.id } }
    } } }
    conversation

    expect { post '/api/v1/messages', params: body.to_json, headers: headers }
      .not_to(change { BetterTogether::Message.where(sender: other).count })
    expect(response).to have_http_status(:bad_request)
  end

  it 'makes the signed-in person the sender of a new message' do
    message = BetterTogether::Message.new(conversation:, sender: other)
    resource = BetterTogether::Api::V1::MessageResource.new(message, { current_person: user.person, current_user: user })

    resource.run_callbacks(:save)

    expect(message.sender).to eq(user.person)
  end
end
