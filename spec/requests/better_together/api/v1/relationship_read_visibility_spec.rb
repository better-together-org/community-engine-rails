# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'API relationship reads show only what the caller may see', :skip_host_setup do
  let(:reader) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(reader) }

  before { configure_host_platform }

  def person_with_privacy(privacy)
    # A person who already holds this level; opening it up is covered by the consent specs.
    create(:better_together_user, :confirmed).person.tap { |person| person.update_columns(privacy:) } # rubocop:disable Rails/SkipsModelValidations
  end

  def join(community, person)
    create(:better_together_person_community_membership, joinable: community, member: person)
  end

  def read(path)
    get path, headers: headers
    expect(response).to have_http_status(:ok), response.body
    JSON.parse(response.body)
  end

  def ids(records)
    Array(records).map { |record| record['id'] }
  end

  it 'leaves private people out of the members of a public community', :aggregate_failures do
    community = create(:better_together_community, privacy: 'public')
    shown = person_with_privacy('public')
    hidden = person_with_privacy('private')
    [shown, hidden].each { |person| join(community, person) }

    ["/api/v1/communities/#{community.id}/members",
     "/api/v1/communities/#{community.id}/relationships/members"].each do |path|
      expect(ids(read(path)['data'])).to include(shown.id)
      expect(ids(read(path)['data'])).not_to include(hidden.id)
    end
    expect(ids(read("/api/v1/communities/#{community.id}?include=members")['included'])).not_to include(hidden.id)
  end

  it 'leaves private communities out of the communities of a public person', :aggregate_failures do
    person = person_with_privacy('public')
    shown = create(:better_together_community, privacy: 'public')
    hidden = create(:better_together_community, privacy: 'private')
    [shown, hidden].each { |community| join(community, person) }

    listed = ids(read("/api/v1/people/#{person.id}/communities")['data'])

    expect(listed).to include(shown.id)
    expect(listed).not_to include(hidden.id)
  end

  it 'still lists your own private communities' do
    mine = create(:better_together_community, privacy: 'private')
    join(mine, reader.person)

    expect(ids(read("/api/v1/people/#{reader.person.id}/communities")['data'])).to include(mine.id)
  end
end
