# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API identity of a private conversation partner', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let(:partner) { create(:better_together_person, name: 'Quiet Partner', privacy: 'private') }
  let!(:conversation) do
    create(:better_together_conversation, creator: partner, participants: [partner, user.person])
  end

  def included_people
    JSON.parse(response.body).fetch('included', []).select { |item| item['type'] == 'people' }
  end

  it 'includes the partner among the participants (AC-V10)' do
    get "/api/v1/conversations/#{conversation.id}?include=participants", headers: headers

    expect(response).to have_http_status(:ok)
    expect(included_people.map { |item| item['id'] }).to include(partner.id)
  end

  it 'includes the partner as a message sender' do
    get '/api/v1/messages?include=sender', headers: headers

    expect(included_people.map { |item| item['id'] }).to include(partner.id)
  end

  it 'does not open or list the partner profile' do
    get "/api/v1/people/#{partner.id}", headers: headers
    expect(response).to have_http_status(:not_found)

    get '/api/v1/people', headers: headers
    expect(JSON.parse(response.body)['data'].map { |item| item['id'] }).not_to include(partner.id)
  end

  it 'returns the partner from the related-resource links' do
    message = conversation.messages.first

    get "/api/v1/conversations/#{conversation.id}/participants", headers: headers
    expect(JSON.parse(response.body)['data'].map { |item| item['id'] }).to include(partner.id)

    get "/api/v1/messages/#{message.id}/sender", headers: headers
    expect(JSON.parse(response.body).dig('data', 'id')).to eq(partner.id)
  end

  it 'gives no more than the name and picture of a partner' do
    get "/api/v1/conversations/#{conversation.id}?include=participants", headers: headers
    attributes = included_people.find { |item| item['id'] == partner.id }.fetch('attributes')

    expect(attributes.keys).to contain_exactly('name', 'profile_image_url')
  end

  it 'cannot be probed with filters or sorting on hidden fields' do
    url = "/api/v1/conversations/#{conversation.id}/participants"

    ['filter[privacy]=private', "filter[identifier]=#{partner.identifier}"].each do |filter|
      get "#{url}?#{filter}", headers: headers
      expect(JSON.parse(response.body).fetch('data', [])).to be_empty
    end

    %w[privacy identifier slug].each do |field|
      get "#{url}?sort=#{field}", headers: headers
      expect(response).to have_http_status(:bad_request)
    end
  end
end
