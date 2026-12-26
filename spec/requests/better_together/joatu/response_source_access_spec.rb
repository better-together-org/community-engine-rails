# frozen_string_literal: true

require 'rails_helper'

# Being allowed to create an offer or request does not allow copying from, or linking to, one you cannot see.
RSpec.describe 'Responding to an offer or request', :as_user do
  let(:locale) { I18n.default_locale }
  let(:hidden_text) { 'Spare key is under the green pot' }
  let!(:hidden_request) do
    create(:better_together_joatu_request, privacy: 'private', status: 'open', name: hidden_text)
  end
  let!(:hidden_offer) { create(:better_together_joatu_offer, privacy: 'private', status: 'open', name: hidden_text) }
  let!(:open_request) { create(:better_together_joatu_request, privacy: 'public', status: 'open', name: 'Ladder') }

  def offer_params(source)
    attributes = attributes_for(:better_together_joatu_offer).slice(:name, :description)
    { joatu_offer: attributes.merge(
      category_ids: [create(:better_together_joatu_category).id],
      response_links_as_response_attributes: { '0' => { source_type: source.class.to_s, source_id: source.id,
                                                        response_type: 'BetterTogether::Joatu::Offer' } }
    ) }
  end

  it 'does not prefill a new offer from a request the person cannot see', :aggregate_failures do
    get better_together.new_joatu_offer_path(locale:, source_type: hidden_request.class.to_s,
                                             source_id: hidden_request.id)

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden_text)
  end

  it 'does not prefill a new request from an offer the person cannot see', :aggregate_failures do
    get better_together.new_joatu_request_path(locale:, source_type: hidden_offer.class.to_s,
                                               source_id: hidden_offer.id)

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden_text)
  end

  it 'does not copy a hidden source into a new response', :aggregate_failures do
    [hidden_request, hidden_offer].each do |source|
      expect do
        post better_together.joatu_response_links_path(locale:),
             params: { source_type: source.class.to_s, source_id: source.id }
      end.not_to(change { [BetterTogether::Joatu::Offer.count, BetterTogether::Joatu::Request.count] })
    end
  end

  it 'does not link a new offer to a hidden request', :aggregate_failures do
    expect { post better_together.joatu_offers_path(locale:), params: offer_params(hidden_request) }
      .not_to change(BetterTogether::Joatu::ResponseLink, :count)

    expect(response).to have_http_status(:not_found)
    expect(hidden_request.reload.status).to eq('open')
  end

  it 'still prefills and links from a request the person can see', :aggregate_failures do
    get better_together.new_joatu_offer_path(locale:, source_type: open_request.class.to_s, source_id: open_request.id)
    expect(response.body).to include('Ladder')

    expect { post better_together.joatu_offers_path(locale:), params: offer_params(open_request) }
      .to change(BetterTogether::Joatu::ResponseLink, :count).by(1)
  end
end
