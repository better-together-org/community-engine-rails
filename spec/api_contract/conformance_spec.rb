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
      expect(ApiContractConformance::EXERCISED).to include("get /api/v1/#{name}")
    end
  end

  it 'DOC-3 answers a password reset as documented' do
    user = create(:better_together_user, :confirmed)
    patch '/api/auth/password', params: { user: { reset_password_token: user.send(:set_reset_password_token),
                                                  password: 'Harbour-Lantern-7492!q',
                                                  password_confirmation: 'Harbour-Lantern-7492!q' } }, as: :json

    expect(response).to have_http_status(:no_content)
  end

  it 'KEEP-3 fails a response that carries an undeclared field' do
    body = { data: { id: role.id, type: 'roles', attributes: { surprise: true } } }.to_json
    stubbed = ActionDispatch::TestResponse.new(200, { 'content-type' => 'application/vnd.api+json' }, [body])
    get "/api/v1/roles/#{role.id}", headers: headers

    expect { ApiContractConformance.check!(:get, "/api/v1/roles/#{role.id}", request, stubbed) }.to raise_error(ApiContractConformance::Mismatch)
  end
end
