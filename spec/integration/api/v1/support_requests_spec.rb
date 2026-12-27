# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'API V1 - Support requests', :skip_host_setup do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:token) { api_sign_in_and_get_token(user) }
  let(:Authorization) { "Bearer #{token}" }
  let(:Accept) { 'application/vnd.api+json' }
  let(:support_request) do
    create(:better_together_support_request, platform: BetterTogether::Platform.find_by!(host: true),
                                             requester: user.person)
  end

  before do
    configure_host_platform
    support_request
  end

  def self.authenticated_operation(tag, description)
    tags tag
    produces 'application/vnd.api+json'
    description description
    security [{ bearer_auth: [] }]
    parameter name: :Authorization, in: :header, type: :string, required: true
  end

  def self.body_parameter(type, attributes)
    consumes 'application/vnd.api+json'
    parameter name: :body, in: :body, schema: {
      type: :object,
      properties: {
        data: {
          type: :object,
          properties: {
            type: { type: :string, example: type },
            attributes: { type: :object, properties: attributes.index_with { { type: :string } } }
          }
        }
      }
    }
  end

  path '/api/v1/support_requests' do
    get 'List support requests' do
      authenticated_operation 'Support', 'Your own requests, and those your support role answers. 25 per page.'
      parameter name: 'page[number]', in: :query, type: :integer, required: false

      response '200', 'requests listed' do
        run_test!
      end
    end

    post 'Open a support request' do
      authenticated_operation 'Support', 'In your own name, to your platform. Community-bound credentials are refused.'
      body_parameter 'support_requests', %i[subject category body]

      response '201', 'request opened' do
        let(:body) { { data: { attributes: { subject: 'Help', category: 'technical', body: 'Broken' } } } }

        run_test!
      end
    end
  end

  path '/api/v1/support_requests/{id}' do
    parameter name: :id, in: :path, type: :string
    let(:id) { support_request.id }

    get 'Read a support request' do
      authenticated_operation 'Support', 'Not found unless the request is yours or your support role covers it.'

      response '200', 'request found' do
        run_test!
      end
    end
  end

  path '/api/v1/support_requests/{support_request_id}/messages' do
    parameter name: :support_request_id, in: :path, type: :string
    let(:support_request_id) { support_request.id }

    get 'List messages' do
      authenticated_operation 'Support', 'The thread. Internal notes are listed for support staff only.'

      response '200', 'messages listed' do
        run_test!
      end
    end

    post 'Add a message' do
      authenticated_operation 'Support', 'A reply, or with kind internal_note a note that only support staff may write.'
      body_parameter 'support_messages', %i[body kind]

      response '201', 'message added' do
        let(:body) { { data: { attributes: { body: 'More detail' } } } }

        run_test!
      end
    end
  end

  path '/api/v1/support_requests/{support_request_id}/events' do
    parameter name: :support_request_id, in: :path, type: :string
    let(:support_request_id) { support_request.id }
    let(:user) { find_or_create_test_user('manager@example.test', 'SecureTest123!@#', :platform_manager) }
    # Staff never see the history of their own request.
    let(:support_request) do
      create(:better_together_support_request, platform: BetterTogether::Platform.find_by!(host: true),
                                               requester: create(:better_together_person))
    end

    get 'List the history of a request' do
      authenticated_operation 'Support', 'For the support staff who answer the request.'

      response '200', 'history listed' do
        run_test!
      end
    end
  end
end
