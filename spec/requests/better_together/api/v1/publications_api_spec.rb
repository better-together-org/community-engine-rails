# frozen_string_literal: true

require 'rails_helper'

RSpec::Matchers.define_negated_matcher :not_change, :change unless RSpec::Matchers.method_defined?(:not_change)

# AC-P12: the API enforces the same rules as the screens.
RSpec.describe 'BetterTogether::Api::V1 publication records', :no_auth do
  let(:host) { BetterTogether::Platform.find_by(host: true) }
  let(:community) { create(:better_together_community, platform: host, privacy: 'public') }
  let(:publication) { create(:better_together_publication, community:, title: 'Field Notes') }
  let(:volume) { create(:better_together_publication_volume, publication:, number: 4) }
  let!(:issue) { create(:better_together_publication_issue, volume:, number: 2, title: 'Autumn issue') }
  let!(:draft) { create(:better_together_publication_issue, volume:, number: 3, published_at: nil) }
  let(:member) { create(:better_together_user, :confirmed) }
  let(:manager) do
    create(:better_together_user, :confirmed).tap do |user|
      make_content_manager(user.person, publication)
      grant_content_publishing_agreement(user.person)
    end
  end

  def body = JSON.parse(response.body)

  def headers_for(user)
    api_auth_headers(user, token: api_sign_in_and_get_token(user))
      .merge('Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json')
  end

  def listed(type, user)
    get "/api/v1/#{type}", headers: headers_for(user)
    body['data'].pluck('id')
  end

  def send_data(verb, path, attributes, user:)
    type, id = path.split('/')
    public_send(verb, "/api/v1/#{path}", headers: headers_for(user),
                                         params: { data: { type:, id:, attributes: }.compact }.to_json)
  end

  it 'lists published records to a member and drafts only to a content manager', :aggregate_failures do
    expect(listed('publication_issues', member)).to contain_exactly(issue.id)
    expect(listed('publication_issues', manager)).to contain_exactly(issue.id, draft.id)
  end

  it 'reads the parent id and translated fields' do
    get "/api/v1/publication_issues/#{issue.id}", headers: headers_for(member)

    expect(body.dig('data', 'attributes'))
      .to include('publication_volume_id' => volume.id, 'title' => 'Autumn issue', 'number' => 2)
  end

  it 'lets a content manager build a volume, an issue and an article', :aggregate_failures do
    send_data(:post, 'publication_volumes',
              { publication_id: publication.id, number: 9, year: 2027 }, user: manager)
    expect(response).to have_http_status(:created)
    created = BetterTogether::PublicationVolume.find(body.dig('data', 'id'))

    send_data(:post, 'publication_issues',
              { publication_volume_id: created.id, number: 1, title: 'First', overview: '<p>Hello</p>',
                privacy: 'private' }, user: manager)
    expect(response).to have_http_status(:created)
    new_issue = BetterTogether::PublicationIssue.find(body.dig('data', 'id'))
    expect(new_issue.overview.to_plain_text).to eq('Hello')

    send_data(:post, 'publication_articles',
              { publication_issue_id: new_issue.id, title: 'Morels', start_page: 2 }, user: manager)
    expect(response).to have_http_status(:created)
  end

  it 'judges a change on the stored record, not on the values being sent' do
    reader = create(:better_together_user, :confirmed, :platform_manager)
    BetterTogether::PersonCommunityMembership.create!(
      joinable: community, member: reader.person, status: 'active',
      role: BetterTogether::Role.find_default('community_member', platform: host)
    )
    issue.update!(privacy: 'private')

    send_data(:patch, "publication_issues/#{issue.id}", { privacy: 'public', title: 'Taken' }, user: reader)

    expect(issue.reload).to have_attributes(privacy: 'private', title: 'Autumn issue')
  end

  it 'refuses writes by someone who does not manage the community', :aggregate_failures do
    send_data(:post, 'publication_volumes',
              { publication_id: publication.id, number: 9 }, user: member)
    expect(response).not_to have_http_status(:created)
    send_data(:patch, "publication_issues/#{issue.id}", { title: 'Taken' },
              user: member)
    expect(response).to have_http_status(:not_found)
    expect(issue.reload.title).to eq('Autumn issue')
  end

  it 'refuses a manager of another community creating under this publication', :aggregate_failures do
    elsewhere = create(:better_together_publication, community: create(:better_together_community, platform: host))
    outsider = create(:better_together_user, :confirmed)
    make_content_manager(outsider.person, elsewhere)
    grant_content_publishing_agreement(outsider.person)

    expect do
      send_data(:post, 'publication_volumes', { publication_id: publication.id, number: 9 }, user: outsider)
      send_data(:post, 'publication_issues', { publication_volume_id: volume.id, number: 9 }, user: outsider)
      send_data(:post, 'publication_articles', { publication_issue_id: issue.id, title: 'Theirs' }, user: outsider)
    end.to not_change(BetterTogether::PublicationVolume.where(number: 9), :count)
       .and not_change(BetterTogether::PublicationIssue, :count)
       .and not_change(BetterTogether::PublicationArticle, :count)
    send_data(:post, 'publications', { community_id: community.id, title: 'Theirs' }, user: outsider)
    expect(response).not_to have_http_status(:created)
  end

  it 'does not let a record be moved to another parent', :aggregate_failures do
    other = create(:better_together_publication_volume, publication:, number: 5)

    send_data(:patch, "publication_issues/#{issue.id}",
              { publication_volume_id: other.id }, user: manager)

    expect(response).to have_http_status(:bad_request)
    expect(issue.reload.publication_volume_id).to eq(volume.id)
  end

  it 'refuses a file the writer may not choose', :aggregate_failures do
    someone = create(:better_together_person)
    upload = create(:better_together_upload, creator: someone, privacy: 'private', platform: host)
    upload.file.attach(io: StringIO.new('%PDF-1.4'), filename: 'theirs.pdf', content_type: 'application/pdf')

    send_data(:patch, "publication_issues/#{issue.id}", { upload_id: upload.id },
              user: manager)

    expect(response).to have_http_status(:forbidden)
    expect(issue.reload.upload_id).not_to eq(upload.id)
  end

  it 'does not let a read-only token change anything', :aggregate_failures do
    token = create(:better_together_oauth_access_token, resource_owner: manager, scopes: 'read')

    delete "/api/v1/publication_issues/#{issue.id}",
           headers: { 'Authorization' => "Bearer #{token.plaintext_token}", 'Accept' => 'application/vnd.api+json' }

    expect(response).to have_http_status(:forbidden)
    expect(issue.reload).to be_present
  end

  it 'refuses a sort by a translated field' do
    get '/api/v1/publication_issues?sort=title', headers: headers_for(member)

    expect(response).to have_http_status(:bad_request)
  end

  describe 'an agent credential limited to one community' do
    let(:operator) { create(:better_together_user, :confirmed, :platform_manager).person }
    let(:robot) { create(:robot, platform: host) }
    let(:application) do
      create(:better_together_oauth_application, owner: operator, robot:, platform: host, community:,
                                                 scopes: 'read admin', redirect_uri: 'urn:ietf:wg:oauth:2.0:oob')
    end
    let(:headers) do
      create(:better_together_agent_grant, robot:, operator:, platform: host, community:, scopes: %w[read admin])
      post '/api/oauth/token', params: { grant_type: 'client_credentials', client_id: application.uid,
                                         client_secret: application.plaintext_secret, scope: 'read admin' }
      { 'Authorization' => "Bearer #{body['access_token']}",
        'Content-Type' => 'application/vnd.api+json', 'Accept' => 'application/vnd.api+json' }
    end

    it "sees that community's publications and no volumes, issues or articles", :aggregate_failures do
      elsewhere = create(:better_together_publication, community: create(:better_together_community, platform: host))

      get '/api/v1/publications', headers: headers
      expect(body['data'].pluck('id')).to include(publication.id)
      expect(body['data'].pluck('id')).not_to include(elsewhere.id)
      get '/api/v1/publication_issues', headers: headers
      expect(body['data']).to be_empty
    end

    it 'cannot create a volume' do
      post '/api/v1/publication_volumes', headers: headers, params: {
        data: { type: 'publication_volumes', attributes: { publication_id: publication.id, number: 9 } }
      }.to_json

      expect(response).to have_http_status(:forbidden)
    end
  end
end
