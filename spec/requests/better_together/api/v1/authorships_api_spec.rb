# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::Authorships', :no_auth do
  let(:platform_manager_user) { create(:better_together_user, :confirmed, :platform_manager) }
  let(:platform_manager_token) { api_sign_in_and_get_token(platform_manager_user) }
  let(:platform_manager_headers) { api_auth_headers(platform_manager_user, token: platform_manager_token) }
  let(:jsonapi_headers) { { 'Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json' } }
  let(:page) { create(:better_together_page, creator: platform_manager_user.person, privacy: 'private') }
  let(:robot) { create(:better_together_robot, platform: BetterTogether::Platform.find_by(host: true)) }

  describe 'POST /api/v1/authorships' do
    it 'creates a governed robot authorship for a page' do
      # Force-create `robot` and `page` before measuring the Authorship count
      # delta below. `page` auto-grants its creator an authorship via
      # `Page#add_creator_as_author` (an after_commit :on create callback), so
      # creating it lazily inside the `expect { }.to change(...)` block would
      # inflate the observed delta with that unrelated authorship.
      robot_id = robot.id
      page_id = page.id

      expect do
        post '/api/v1/authorships',
             params: {
               data: {
                 type: 'authorships',
                 attributes: {
                   author_id: robot_id,
                   author_type: 'BetterTogether::Robot',
                   authorable_id: page_id,
                   authorable_type: 'BetterTogether::Page',
                   role: 'author',
                   contribution_type: 'documentation',
                   position: 1
                 }
               }
             }.to_json,
             headers: platform_manager_headers.merge(jsonapi_headers)
      end.to change(BetterTogether::Authorship, :count).by(1)

      expect(response).to have_http_status(:created)
      authorship = BetterTogether::Authorship.order(created_at: :desc).first
      expect(authorship.author).to eq(robot)
      expect(authorship.authorable).to eq(page)
      expect(authorship.role).to eq('author')
      expect(authorship.contribution_type).to eq('documentation')
    end

    it 'stores and returns the page numbers of a credit (AC-P7)' do
      attributes = { author_id: robot.id, author_type: 'BetterTogether::Robot', authorable_id: page.id,
                     authorable_type: 'BetterTogether::Page', role: 'photographer', pages: '12-15' }

      post '/api/v1/authorships', params: { data: { type: 'authorships', attributes: } }.to_json,
                                  headers: platform_manager_headers.merge(jsonapi_headers)

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body).dig('data', 'attributes', 'pages')).to eq('12-15')
      expect(BetterTogether::Authorship.find_by(author: robot, role: 'photographer').pages).to eq('12-15')
    end

    it "refuses to credit another platform's page (AC-P10)" do
      elsewhere = create(:better_together_page, platform: create(:better_together_platform))
      attributes = { author_id: robot.id, author_type: 'BetterTogether::Robot', authorable_id: elsewhere.id,
                     authorable_type: 'BetterTogether::Page', role: 'editor' }

      expect do
        post '/api/v1/authorships', params: { data: { type: 'authorships', attributes: } }.to_json,
                                    headers: platform_manager_headers.merge(jsonapi_headers)
      end.not_to change(BetterTogether::Authorship, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "refuses to move a credit onto another platform's page (AC-P10)" do
      here = create(:better_together_page)
      elsewhere = create(:better_together_page, platform: create(:better_together_platform))
      credit = BetterTogether::Authorship.create!(author: robot, authorable: here, role: 'editor')

      patch "/api/v1/authorships/#{credit.id}",
            params: { data: { type: 'authorships', id: credit.id, attributes: { authorable_id: elsewhere.id } } }.to_json,
            headers: platform_manager_headers.merge(jsonapi_headers)

      expect(credit.reload.authorable_id).to eq(here.id)
      expect(response).not_to be_successful
    end
  end
end
