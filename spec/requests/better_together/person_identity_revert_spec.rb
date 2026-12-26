# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Taking a profile choice back, and what stays hidden', :no_auth do
  let(:locale) { I18n.default_locale }
  let(:platform) { BetterTogether::Platform.find_by(host: true) }
  let(:user) { create(:better_together_user, :confirmed) }
  let(:person) do
    user.person.tap do |record|
      record.update!(name: 'Robin Example')
      record.profile_image.attach(io: File.open(BetterTogether::Engine.root.join('spec/fixtures/files/publication_cover.png')),
                                  filename: 'portrait.png', content_type: 'image/png')
    end
  end
  let(:picture_path) { BetterTogether::MediaUrlBuilder.proxy_path_for(person.profile_image) }

  before do
    platform.update!(privacy: 'public', feature_gate_rollouts: { 'public_profiles' => 'stable' })
    Current.platform = platform
    create(:better_together_person_community_membership, member: person, joinable: platform.community, status: 'active')
    choose(privacy: 'public')
    picture_path
  end

  def choose(**attributes)
    person.update_columns(attributes) # rubocop:disable Rails/SkipsModelValidations
    BetterTogether::PersonIdentity.expire_cache_stamp
  end

  it 'stops serving a picture and page on the next request after returning to private (AC-V19)' do
    get picture_path
    expect(response).to have_http_status(:ok)
    expect(response.headers['Cache-Control']).to include('must-revalidate')

    choose(privacy: 'private')

    get picture_path
    expect(response).to have_http_status(:unauthorized)
    get better_together.person_path(person, locale:)
    expect(response.body).not_to include('Robin Example')
  end

  it 'shows a signed-out reader the picture of someone who chose to be named in credits (AC-V16)' do
    choose(privacy: 'private', identity_disclosure: 'named')
    get picture_path
    expect(response).to have_http_status(:ok)

    choose(anonymous_credits: true)
    get picture_path
    expect(response).to have_http_status(:unauthorized)
  end

  it 'revalidates a picture when only the visibility gate is on (AC-V19)' do
    platform.update!(feature_gate_rollouts: { 'profile_visibility' => 'stable' })

    get picture_path

    expect(response.headers['Cache-Control']).to include('must-revalidate')
    expect(response.headers['Cache-Control']).not_to include('public', 'immutable')
    expect(response.headers['X-BTS-Cache-Scope']).to eq('private')
  end

  it 'keeps a named credit picture from a platform the person does not belong to (AC-V16)' do
    choose(privacy: 'private', identity_disclosure: 'named')
    BetterTogether::PersonCommunityMembership.where(member: person).destroy_all
    BetterTogether::PersonPlatformMembership.where(member: person).destroy_all

    get picture_path

    expect(response).to have_http_status(:unauthorized)
  end

  it 'gives a named credit picture on a private platform to its members only (AC-V16)' do
    platform.update!(privacy: 'private')
    choose(privacy: 'private', identity_disclosure: 'named')
    sign_in create(:better_together_user, :confirmed)

    get picture_path

    expect(response).not_to have_http_status(:ok)
  end

  it 'asks search engines not to index a profile that is not public (AC-V20)' do
    choose(privacy: 'community')
    member = find_or_create_test_user('revert-member@example.test', 'SecureTest123!@#', :user)
    create(:better_together_person_community_membership, member: member.person, joinable: platform.community,
                                                         status: 'active')
    sign_in member

    get better_together.person_path(person, locale:)

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('meta[name="robots"]')['content']).to eq('noindex,nofollow')
  end

  it 'gives a signed-out visitor no people directory (AC-V20)' do
    get better_together.people_path(locale:)

    expect(response).not_to have_http_status(:ok)
    expect(response.body).not_to include('Robin Example')
  end

  it 'lists no draft on a profile for someone who may not edit it (AC-V20)' do
    create(:better_together_post, title: 'Unfinished thought', privacy: 'public', published_at: nil, creator: person,
                                  author: person)

    get better_together.person_path(person, locale:)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('Unfinished thought')
  end

  it 'counts profiles for an operator without naming anyone (AC-V11)' do
    lines = BetterTogether::ProfileVisibility::Report.new.lines

    expect(lines.first).to start_with('platform,privacy')
    expect(lines.join).not_to include('Robin')
  end
end
