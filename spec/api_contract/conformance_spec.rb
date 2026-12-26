# frozen_string_literal: true

require 'rails_helper'

# One real request per documented resource operation, so the document is compared with live responses.
RSpec.describe 'API contract conformance', :skip_host_setup, type: :request do
  let(:manager) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:headers) { api_auth_headers(manager) }
  let(:community) { create(:better_together_community, creator: manager.person) }
  let(:person) { create(:better_together_person, privacy: 'public') }
  let(:role) { create(:better_together_role) }

  before { configure_host_platform }

  def update_body(type, record, attributes)
    { data: { type:, id: record.id, attributes: } }.to_json
  end

  it 'DOC-3 answers the collection operations as documented' do
    %w[communities people roles].each do |name|
      get "/api/v1/#{name}", headers: headers
      expect(response).to have_http_status(:ok)
    end
  end

  it 'DOC-3 answers the single record operations as documented' do
    { communities: community, people: person, roles: role }.each do |name, record|
      get "/api/v1/#{name}/#{record.id}", headers: headers
      expect(response).to have_http_status(:ok)
    end
    get '/api/v1/people/me', headers: headers
    expect(response).to have_http_status(:ok)
  end

  it 'DOC-3 answers a change as documented' do
    patch "/api/v1/communities/#{community.id}", params: update_body('communities', community, name: 'Renamed'),
                                                 headers: headers

    expect(response).to have_http_status(:ok)
  end

  it 'DOC-4 refuses anonymous callers as documented' do
    %w[communities people roles].each do |name|
      get "/api/v1/#{name}", headers: { 'Accept' => 'application/vnd.api+json' }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it 'DOC-3 answers a password reset as documented' do
    user = create(:better_together_user, :confirmed)
    patch '/api/auth/password', params: { user: { reset_password_token: user.send(:set_reset_password_token),
                                                  password: 'Harbour-Lantern-7492!q',
                                                  password_confirmation: 'Harbour-Lantern-7492!q' } }, as: :json

    expect(response).to have_http_status(:no_content)
  end

  it 'DOC-3 creates and deletes a community as documented' do
    post '/api/v1/communities', headers: headers, params: {
      data: { type: 'communities', attributes: { name: 'Documented', description: 'Made by the contract spec' } }
    }.to_json
    expect(response).to have_http_status(:created), response.body

    public_community = create(:better_together_community, privacy: 'public', creator: manager.person)
    delete "/api/v1/communities/#{public_community.id}", headers: headers
    expect(response).to have_http_status(:no_content), response.body
  end

  it 'DOC-3 creates a person as documented' do
    # Creating people is an opt-in permission, so grant it to this spec's manager.
    BetterTogether::Platform.find_by(host: true).person_platform_memberships.find_by!(member: manager.person)
                            .role.assign_resource_permissions(%w[create_person])

    post '/api/v1/people', headers: headers,
                           params: { data: { type: 'people', attributes: { name: 'Documented Person' } } }.to_json

    expect(response).to have_http_status(:created), response.body
  end

  it 'DOC-3 changes a person as documented' do
    patch "/api/v1/people/#{manager.person.id}", headers: headers,
                                                 params: update_body('people', manager.person, name: 'Renamed')

    expect(response).to have_http_status(:ok), response.body
  end

  it 'KEEP-3 fails a status the document does not declare' do
    get "/api/v1/roles/#{role.id}", headers: headers
    stubbed = ActionDispatch::TestResponse.new(500, { 'content-type' => 'application/json' }, ['{"error":"boom"}'])

    expect { BetterTogether::ApiContract::Conformance.check!(:get, "/api/v1/roles/#{role.id}", request, stubbed) }
      .to raise_error(BetterTogether::ApiContract::Conformance::Mismatch)
  end

  it 'KEEP-3 fails a response that carries an undeclared field' do
    body = { data: { id: role.id, type: 'roles', attributes: { surprise: true } } }.to_json
    stubbed = ActionDispatch::TestResponse.new(200, { 'content-type' => 'application/vnd.api+json' }, [body])
    get "/api/v1/roles/#{role.id}", headers: headers

    expect { BetterTogether::ApiContract::Conformance.check!(:get, "/api/v1/roles/#{role.id}", request, stubbed) }.to raise_error(BetterTogether::ApiContract::Conformance::Mismatch)
  end
end
