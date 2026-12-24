# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::Follows', :no_auth, :notices do
  let(:platform) { BetterTogether::Platform.find_by!(host: true) }
  let(:community) { create(:better_together_community, platform:, privacy: 'public') }
  let!(:member) { notice_member(platform) }
  let(:topic) { create(:better_together_post, platform:, community:, privacy: 'public', published_at: 1.day.ago) }

  before { Current.platform = platform }

  after { Current.platform = nil }

  def call(verb, path, user, payload = nil)
    headers = user ? api_auth_headers(user, token: api_sign_in_and_get_token(user)) : {}
    public_send(verb, "/api/v1/#{path}", params: payload&.to_json, headers:)
  end

  def choose(user, post, state)
    attributes = { followable_type: 'BetterTogether::Post', followable_id: post.id, state: }
    call(:post, 'follows', user, { data: { type: 'follows', attributes: } })
  end

  def listed
    JSON.parse(response.body).fetch('data').pluck('id')
  end

  it 'AC-X5 sets and changes a choice, keeping one row', :aggregate_failures do
    choose(member, topic, 'following')
    expect(response).to have_http_status(:created)
    expect(JSON.parse(response.body).dig('data', 'attributes')).to include('followable_id' => topic.id)
    choose(member, topic, 'muted')
    expect(response).to have_http_status(:ok)

    expect(BetterTogether::Follow.where(person_id: member.person.id).sole).to be_muted
  end

  it "AC-X5 lists only the caller's own follows and hides them from others", :aggregate_failures do
    follow = BetterTogether::Follow.create!(platform:, person: member.person, followable: topic)

    call(:get, 'follows', member)
    expect(listed).to eq([follow.id])
    other = notice_member(platform)
    call(:get, 'follows', other)
    expect(listed).to be_empty
    call(:get, "follows/#{follow.id}", other)
    expect(response).to have_http_status(:not_found)
  end

  it 'AC-X5 refuses a post the caller cannot read, an unknown type and signed-out callers', :aggregate_failures do
    hidden = create(:better_together_post, platform:, community:, privacy: 'private', published_at: 1.day.ago)

    choose(member, hidden, 'following')
    expect(response).to have_http_status(:not_found)
    attributes = { followable_type: 'BetterTogether::Person', followable_id: member.person.id, state: 'following' }
    call(:post, 'follows', member, { data: { type: 'follows', attributes: } })
    expect(response).to have_http_status(:not_found)
    choose(nil, topic, 'following')
    expect(response).to have_http_status(:not_found)
    expect(BetterTogether::Follow.where(person_id: member.person.id).of(hidden)).to be_empty
  end
end
