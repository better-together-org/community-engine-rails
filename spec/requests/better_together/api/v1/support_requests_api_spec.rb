# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::SupportRequests', :no_auth, :support_platforms do
  let(:url) { '/api/v1/support_requests' }
  let!(:support_request) do
    create(:better_together_support_request, platform: host, requester: member.person, subject: 'Please help')
  end

  before do
    create(:better_together_support_message, support_request:, author: member.person, body: 'Mine')
    create(:better_together_support_message, support_request:, author: host_staff.person, kind: 'internal_note',
                                             body: 'Staff only')
  end

  def headers_for(user) = api_auth_headers(user, token: api_sign_in_and_get_token(user))

  def data = JSON.parse(response.body)['data']

  def attributes_of(key) = data.map { |item| item['attributes'][key] }

  it 'gives the person who asked their own requests and replies, never notes or history', :aggregate_failures do
    headers = headers_for(member)

    get url, headers: headers
    expect(attributes_of('subject')).to eq(['Please help'])

    get "#{url}/#{support_request.id}/messages", headers: headers
    expect(attributes_of('body')).to eq(['Mine'])

    get "#{url}/#{support_request.id}/events", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  it 'gives support staff notes and history, and records that they read them', :aggregate_failures do
    headers = headers_for(host_staff)

    get "#{url}/#{support_request.id}/messages", headers: headers
    expect(attributes_of('body')).to contain_exactly('Mine', 'Staff only')

    get "#{url}/#{support_request.id}/events", headers: headers
    expect(attributes_of('action')).to include('viewed')
  end

  it 'answers as not found for anyone else', :aggregate_failures do
    headers = headers_for(create(:better_together_user, :confirmed))

    get url, headers: headers
    expect(data).to be_empty

    ["#{url}/#{support_request.id}", "#{url}/#{support_request.id}/messages"].each do |path|
      get path, headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  it 'opens a request and adds to its thread in the caller’s own name', :aggregate_failures do
    headers = headers_for(member)
    attributes = { subject: 'From the app', category: 'technical', body: 'Broken', requester_id: host_staff.person.id }

    post url, params: { data: { attributes: } }.to_json, headers: headers
    expect(response).to have_http_status(:created)
    expect(data['attributes']['requester_id']).to eq(member.person.id)

    post "#{url}/#{data['id']}/messages", params: { data: { attributes: { body: 'More' } } }.to_json, headers: headers
    expect(response).to have_http_status(:created)
  end

  it 'refuses a note from the person who asked' do
    post "#{url}/#{support_request.id}/messages",
         params: { data: { attributes: { body: 'Sneaky', kind: 'internal_note' } } }.to_json,
         headers: headers_for(member)

    expect(response).to have_http_status(:not_found)
  end

  it 'ignores a page parameter it cannot read' do
    get "#{url}?page=2", headers: headers_for(member)

    expect(response).to have_http_status(:ok)
  end

  it 'refuses a new request from a credential bound to one community' do
    allow(Current).to receive(:credential_community).and_return(host.community)
    attributes = { subject: 'Bound', category: 'technical', body: 'No' }

    expect { post url, params: { data: { attributes: } }.to_json, headers: headers_for(member) }
      .not_to change(BetterTogether::SupportRequest, :count)
    expect(response).to have_http_status(:not_found)
  end

  it 'requires sign-in' do
    get url, headers: { 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:unauthorized)
  end
end
