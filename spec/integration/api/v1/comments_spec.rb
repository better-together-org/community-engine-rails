# frozen_string_literal: true

require 'swagger_helper'

RSpec.describe 'API V1 - Comments', :skip_host_setup do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:token) { api_sign_in_and_get_token(user) }
  let(:Authorization) { "Bearer #{token}" }
  let(:Accept) { 'application/vnd.api+json' }
  let(:topic) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago) }
  let(:reply) { BetterTogether::Comment.create!(commentable: topic, creator: user.person, content: 'A reply') }

  before do
    configure_host_platform
    grant_content_publishing_agreement(user.person)
    reply
  end

  path '/api/v1/comments' do
    get 'List replies' do
      tags 'Comments'
      produces 'application/vnd.api+json'
      description 'Replies the signed-in person may read.'
      security [{ bearer_auth: [] }]
      parameter name: :Authorization, in: :header, type: :string, required: true
      parameter name: 'Accept', in: :header, type: :string, required: true
      parameter name: 'filter[commentable_id]', in: :query, type: :string, required: false

      response '200', 'replies listed' do
        run_test!
      end
    end

    post 'Create a reply' do
      tags 'Comments'
      consumes 'application/vnd.api+json'
      produces 'application/vnd.api+json'
      description 'Reply under the same rules as the reply form. Agent credentials are refused.'
      security [{ bearer_auth: [] }]
      parameter name: :Authorization, in: :header, type: :string, required: true
      parameter name: :body, in: :body, schema: {
        type: :object,
        properties: {
          data: {
            type: :object,
            properties: {
              type: { type: :string, example: 'comments' },
              attributes: {
                type: :object,
                properties: {
                  content: { type: :string }, commentable_type: { type: :string }, commentable_id: { type: :string }
                }
              }
            }
          }
        }
      }

      response '201', 'reply created' do
        let(:body) do
          { data: { type: 'comments', attributes: {
            content: 'Hello', commentable_type: 'BetterTogether::Post', commentable_id: topic.id
          } } }
        end

        run_test!
      end
    end
  end

  path '/api/v1/comments/{id}' do
    parameter name: :id, in: :path, type: :string
    let(:id) { reply.id }

    get 'Read a reply' do
      tags 'Comments'
      produces 'application/vnd.api+json'
      security [{ bearer_auth: [] }]
      parameter name: :Authorization, in: :header, type: :string, required: true

      response '200', 'reply found' do
        run_test!
      end
    end

    delete 'Remove a reply' do
      tags 'Comments'
      security [{ bearer_auth: [] }]
      parameter name: :Authorization, in: :header, type: :string, required: true

      response '204', 'reply removed' do
        run_test!
      end
    end
  end
end
