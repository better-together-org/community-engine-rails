# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'How people are named to software and files', :no_auth do
  include McpTestHelpers

  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:author_user) { create(:better_together_user, :confirmed) }
  let(:author) { author_user.person.tap { |p| p.update!(name: 'Robin Example') } }
  let(:post_record) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago, creator: author) }
  let(:pseudonym) { BetterTogether::PersonIdentity.new(author).pseudonym }
  let(:member_user) do
    find_or_create_test_user('machine-member@example.test', 'SecureTest123!@#', :user).tap do |user|
      create(:better_together_person_community_membership, member: user.person, joinable: platform.community,
                                                           status: 'active')
    end
  end

  before do
    platform.update!(privacy: 'public', feature_gate_rollouts: { 'public_profiles' => 'stable' })
    Current.platform = platform
    author.update_columns(anonymous_credits: true) # rubocop:disable Rails/SkipsModelValidations
    pseudonym # computed while the platform is current; a request resets Current
  end

  def community_with_author
    create(:better_together_community, privacy: 'public').tap do |community|
      create(:better_together_person_community_membership, member: author, joinable: community, status: 'active')
    end
  end

  def listed_members(headers)
    community = community_with_author
    get "/api/v1/communities/#{community.id}?include=members", headers: headers
    expect(response).to have_http_status(:ok)
  end

  def listed_member(headers)
    author.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations
    listed_members(headers)
    JSON.parse(response.body).fetch('included').find { |row| row['id'] == author.id }.fetch('attributes')
  end

  it 'leaves a member whose profile is not open to them out of an outsider\'s member list (AC-V15, AC-V18)' do
    author.update_columns(privacy: 'community') # rubocop:disable Rails/SkipsModelValidations

    listed_members(api_auth_headers(create(:better_together_user, :confirmed)))

    expect(response.body).not_to include('Robin Example', author.slug, author.id)
  end

  it 'does not let an outsider filter or sort a member list by what is hidden (AC-V15)' do
    url = "/api/v1/communities/#{community_with_author.id}/members"
    headers = api_auth_headers(create(:better_together_user, :confirmed))

    get "#{url}?filter[identifier]=#{author.identifier}", headers: headers
    expect(response.body).not_to include(author.id)

    get "#{url}?sort=name", headers: headers
    expect(response).to have_http_status(:bad_request)
  end

  it 'names the same person to a member over the API (AC-V9, AC-V18)' do
    expect(listed_member(api_auth_headers(member_user))['name']).to eq('Robin Example')
  end

  it 'applies the same rule to MCP tools (AC-V18)' do
    stub_mcp_request_for(BetterTogether::Mcp::GetPostTool, user: nil)

    result = BetterTogether::Mcp::GetPostTool.new.call(post_id: post_record.id)

    expect(JSON.parse(result)['creator_name']).to eq(pseudonym)
  end

  it 'applies the same rule to calendar files and keeps addresses out (AC-V18)' do
    event = create(:better_together_event, creator: author)

    creator = JSON.parse(BetterTogether::CalendarExport::GoogleCalendarJson.new(event).generate)
                  .dig('items', 0, 'creator')

    expect(creator).to eq('displayName' => pseudonym)
  end

  it 'keeps names out of federation exports (AC-V18)' do
    target = create(:better_together_platform, :community_engine_peer)
    connection = create(:better_together_platform_connection, :active, source_platform: platform,
                                                                       target_platform: target,
                                                                       content_sharing_policy: 'mirror_network_feed',
                                                                       share_posts: true)
    author.update!(federate_content: true)
    post_record.update!(platform:)

    seeds = BetterTogether::Content::FederatedContentExportService.call(connection:, limit: 50).seeds

    expect(seeds.to_json).to include(post_record.id)
    expect(seeds.to_json).not_to include('Robin Example', author.identifier)
  end

  it 'keeps the name out of the page head, where link previews read it (AC-V15)' do
    get better_together.post_path(post_record, locale:)

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('head').to_html).not_to include('Robin Example', author.slug)
  end
end
