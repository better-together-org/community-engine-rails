# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::PostReadStates (AC-F18, AC-X5)', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let(:topic) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago) }
  let(:url) { '/api/v1/post_read_states' }

  def switch_forum_views(rollout)
    platform = BetterTogether::Platform.find_by!(host: true)
    platform.update!(feature_gate_rollouts: platform.feature_gate_rollouts.to_h.merge('forum_views' => rollout))
  end

  before { switch_forum_views('stable') }
  after { switch_forum_views('off') }

  def mark(post)
    payload = { data: { type: 'post_read_states', attributes: { post_id: post.id } } }
    post url, params: payload.to_json, headers: headers
  end

  it 'marks a readable post read and lists only the caller’s marks', :aggregate_failures do
    BetterTogether::PostReadState.read!(create(:better_together_person), topic)

    mark(topic)
    expect(response).to have_http_status(:created)
    get url, headers: headers

    data = JSON.parse(response.body)['data']
    expect(data.map { |item| item['attributes']['post_id'] }).to eq([topic.id])
  end

  it 'records nothing while the forum views are off', :aggregate_failures do
    switch_forum_views('off')
    mark(topic)

    expect(response).to have_http_status(:not_found)
    expect(BetterTogether::PostReadState.where(post: topic)).to be_empty
  end

  it 'answers as not found for a post the caller cannot read' do
    mark(create(:better_together_post, privacy: 'private', published_at: 1.day.ago))

    expect(response).to have_http_status(:not_found)
  end
end
