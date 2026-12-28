# frozen_string_literal: true

require 'rails_helper'

# Nothing a person cannot open may be copied, linked or agreed to by them.
RSpec.describe 'Joatu authorization of private offers and requests', :as_user do
  let(:locale) { I18n.default_locale }
  let(:person) { BetterTogether::User.find_by!(email: 'user@example.test').person }
  let!(:private_offer) { create(:better_together_joatu_offer, privacy: 'private', name: 'Hidden offer') }
  let!(:private_request) { create(:better_together_joatu_request, privacy: 'private', name: 'Hidden request') }
  let!(:own_request) { create(:better_together_joatu_request, creator: person) }
  let!(:own_offer) { create(:better_together_joatu_offer, creator: person) }

  def respond_to_source(source)
    post better_together.joatu_response_links_path(locale:),
         params: { source_type: source.class.name, source_id: source.id }
  end

  def agree(nested, extra = {})
    post better_together.joatu_agreements_path(locale:), params: { joatu_agreement: nested }.merge(extra)
  end

  it 'does not copy a private offer into a request' do
    expect { respond_to_source(private_offer) }.not_to change(BetterTogether::Joatu::Request, :count)
    expect(BetterTogether::Joatu::ResponseLink.where(source: private_offer)).to be_empty
    expect(private_offer.reload.status).to eq('open')
  end

  it 'does not copy a private request into an offer' do
    expect { respond_to_source(private_request) }.not_to change(BetterTogether::Joatu::Offer, :count)
    expect(BetterTogether::Joatu::ResponseLink.where(source: private_request)).to be_empty
  end

  it 'still lets a person respond to a public offer' do
    public_offer = create(:better_together_joatu_offer, privacy: 'public')

    expect { respond_to_source(public_offer) }.to change(BetterTogether::Joatu::Request, :count).by(1)
  end

  it 'does not make an agreement with a private offer, however the ids are sent', :aggregate_failures do
    expect { agree({ offer_id: private_offer.id, request_id: own_request.id }) }
      .not_to change(BetterTogether::Joatu::Agreement, :count)
    expect { agree({ request_id: own_request.id }, offer_id: private_offer.id) }
      .not_to change(BetterTogether::Joatu::Agreement, :count)
  end

  it 'does not make an agreement with a private request' do
    expect { agree({ offer_id: own_offer.id, request_id: private_request.id }) }
      .not_to change(BetterTogether::Joatu::Agreement, :count)
  end

  it 'does not let an agreement be pointed at another offer or request', :aggregate_failures do
    agreement = create(:better_together_joatu_agreement, offer: own_offer, request: create(:better_together_joatu_request))

    patch better_together.joatu_agreement_path(agreement, locale:),
          params: { joatu_agreement: { offer_id: private_offer.id } }
    expect(agreement.reload.offer_id).to eq(own_offer.id)

    patch better_together.joatu_agreement_path(agreement, locale:),
          params: { joatu_agreement: { request_id: private_request.id } }
    expect(agreement.reload.request_id).not_to eq(private_request.id)
  end
end
