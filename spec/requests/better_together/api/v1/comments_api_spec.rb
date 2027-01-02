# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'BetterTogether::Api::V1::Comments (AC-F13, AC-X5)', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let(:topic) { create(:better_together_post, privacy: 'public', published_at: 1.day.ago) }
  let(:url) { '/api/v1/comments' }

  def body_for(commentable_type: 'BetterTogether::Post', commentable_id: topic.id, content: 'From the API')
    { data: { type: 'comments', attributes: { content:, commentable_type:, commentable_id: } } }.to_json
  end

  def create_reply(with: headers, **attributes)
    post url, params: body_for(**attributes), headers: with
  end

  before { grant_content_publishing_agreement(user.person) }

  it 'creates a reply as the signed-in person and announces it', :aggregate_failures do
    expect { create_reply }.to change(BetterTogether::Comment, :count).by(1)
                                                                      .and have_enqueued_job(Noticed::EventJob)

    expect(response).to have_http_status(:created)
    expect(BetterTogether::Comment.last.creator).to eq(user.person)
  end

  it 'records which reply is answered', :aggregate_failures do
    first = create(:comment, commentable: topic, content: 'First')
    payload = { data: { type: 'comments', attributes: { content: 'Answer', commentable_type: 'BetterTogether::Post',
                                                        commentable_id: topic.id, reply_to_id: first.id } } }

    post url, params: payload.to_json, headers: headers

    expect(response).to have_http_status(:created)
    expect(BetterTogether::Comment.find_by!(content: 'Answer').reply_to).to eq(first)
    expect(JSON.parse(response.body).dig('data', 'attributes', 'reply_to_id')).to eq(first.id)
  end

  it 'refuses to answer a reply from another post' do
    elsewhere = create(:comment, commentable: create(:better_together_post, privacy: 'public'), content: 'Elsewhere')
    payload = { data: { type: 'comments', attributes: { content: 'Answer', commentable_type: 'BetterTogether::Post',
                                                        commentable_id: topic.id, reply_to_id: elsewhere.id } } }

    post url, params: payload.to_json, headers: headers

    expect(response).to have_http_status(:unprocessable_content)
  end

  it 'lists the replies of one post' do
    BetterTogether::Comment.create!(commentable: topic, creator: user.person, content: 'Listed')

    get url, params: { filter: { commentable_id: topic.id } }, headers: headers

    expect(JSON.parse(response.body)['data'].map { |d| d['attributes']['content'] }).to eq(['Listed'])
  end

  it 'lists nothing without saying whose replies are wanted' do
    BetterTogether::Comment.create!(commentable: topic, creator: user.person, content: 'Unasked')

    get url, headers: headers

    expect(JSON.parse(response.body)['data']).to be_empty
  end

  it 'lets a moderator remove a reply from someone they have blocked' do
    author = create(:better_together_person)
    reply = BetterTogether::Comment.create!(commentable: topic, creator: author, content: 'Abusive')
    moderator = create(:better_together_user, :confirmed, :platform_manager)
    BetterTogether::PersonBlock.create!(blocker: moderator.person, blocked: author)

    delete "#{url}/#{reply.id}", headers: api_auth_headers(moderator, token: api_sign_in_and_get_token(moderator))

    expect(reply.reload).to have_attributes(content: '', removed_at: be_present)
  end

  it 'refuses a reply when the post does not take replies', :aggregate_failures do
    topic.create_comment_config!(permission: 'disabled')

    expect { create_reply }.not_to change(BetterTogether::Comment, :count)
    expect(response).to have_http_status(:not_found)
  end

  it 'refuses a person who has not accepted the publishing agreement' do
    BetterTogether::AgreementParticipant.where(participant: user.person).destroy_all

    expect { create_reply }.not_to change(BetterTogether::Comment, :count)
  end

  it 'refuses a private post, a record that takes no replies and an unknown type', :aggregate_failures do
    hidden = create(:better_together_post, privacy: 'private')

    expect { create_reply(commentable_id: hidden.id) }.not_to change(BetterTogether::Comment, :count)
    expect { create_reply(commentable_type: 'BetterTogether::Person', commentable_id: user.person.id) }
      .not_to change(BetterTogether::Comment, :count)
    expect { create_reply(commentable_type: 'Nonsense') }.not_to change(BetterTogether::Comment, :count)
  end

  it 'refuses a post on another platform' do
    elsewhere = create(:better_together_post, platform: create(:better_together_platform), privacy: 'public',
                                              published_at: 1.day.ago)

    expect { create_reply(commentable_id: elsewhere.id) }.not_to change(BetterTogether::Comment, :count)
  end

  it 'refuses a signed-out request', :aggregate_failures do
    expect { create_reply(with: { 'Content-Type' => 'application/vnd.api+json' }) }
      .not_to change(BetterTogether::Comment, :count)
    expect(response).to have_http_status(:unauthorized)
  end

  it 'lets the author remove a reply and no other member', :aggregate_failures do
    reply = BetterTogether::Comment.create!(commentable: topic, creator: user.person, content: 'Mine')
    other = create(:better_together_user, :confirmed)

    delete "#{url}/#{reply.id}", headers: api_auth_headers(other, token: api_sign_in_and_get_token(other))
    expect(BetterTogether::Comment.where(id: reply.id)).to exist

    delete "#{url}/#{reply.id}", headers: headers
    expect(reply.reload).to have_attributes(content: '', removed_at: be_present)
  end

  it 'lets only the author edit a reply', :aggregate_failures do
    reply = BetterTogether::Comment.create!(commentable: topic, creator: user.person, content: 'Before')
    other = create(:better_together_user, :confirmed)
    grant_content_publishing_agreement(other.person)
    change = { data: { type: 'comments', id: reply.id, attributes: { content: 'After' } } }.to_json

    patch "#{url}/#{reply.id}", params: change,
                                headers: api_auth_headers(other, token: api_sign_in_and_get_token(other))
    expect(reply.reload.content).to eq('Before')

    patch "#{url}/#{reply.id}", params: change, headers: headers
    expect(reply.reload).to have_attributes(content: 'After', edited_at: be_present)
  end
end
