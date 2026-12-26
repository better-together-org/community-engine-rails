# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Joatu agreement creation over the API', :no_auth do
  let(:user) { create(:better_together_user, :confirmed) }
  let(:headers) { api_auth_headers(user, token: api_sign_in_and_get_token(user)) }
  let!(:own_offer) { create(:better_together_joatu_offer, creator: user.person) }
  let!(:own_request) { create(:better_together_joatu_request, creator: user.person) }

  def agree(offer, request)
    body = { data: { type: 'joatu_agreements', attributes: { terms: 'terms', value: 'value' },
                     relationships: { offer: { data: { type: 'joatu_offers', id: offer.id } },
                                      request: { data: { type: 'joatu_requests', id: request.id } } } } }
    post '/api/v1/joatu_agreements', params: body.to_json, headers:
  end

  it 'refuses a private offer the caller cannot open' do
    hidden = create(:better_together_joatu_offer, privacy: 'private')

    expect { agree(hidden, own_request) }.not_to change(BetterTogether::Joatu::Agreement, :count)
  end

  it 'refuses a private request the caller cannot open' do
    hidden = create(:better_together_joatu_request, privacy: 'private')

    expect { agree(own_offer, hidden) }.not_to change(BetterTogether::Joatu::Agreement, :count)
  end

  it 'still creates one the caller may make' do
    other = create(:better_together_joatu_offer, privacy: 'public')

    expect { agree(other, own_request) }.to change(BetterTogether::Joatu::Agreement, :count).by(1)
  end
end
