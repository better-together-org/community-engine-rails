# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BetterTogether::Billing::PortalsController do
  include_context 'with orders fixtures'
  include_context 'with billing switched on'

  let(:adapter) { BetterTogether::Billing::FakeAdapter.new(capabilities: %i[checkout portal]) }
  let(:buyer_user) { create(:better_together_user, :confirmed, person: buyer) }
  let(:locale) { :en }

  def portal_path = better_together.billing_portal_path(locale:)

  it 'sends a visitor to sign in' do
    post portal_path

    expect(response).to have_http_status(:found)
    expect(response.location).not_to include('fake.test')
  end

  context 'when signed in' do
    before { sign_in buyer_user }

    it 'sends the person to the processor page' do
      Pay::Customer.create!(owner: buyer, platform: host_platform, processor: 'fake', processor_id: 'cus_1', default: true)

      post portal_path

      expect(response).to redirect_to("https://fake.test/portal/#{buyer.id}")
    end

    it 'goes back to the billing page with a notice when there is nothing to manage' do
      post portal_path

      expect(response).to redirect_to(better_together.billing_hub_path(locale:))
      expect(flash[:alert]).to eq(I18n.t('better_together.billing.portal.unavailable'))
    end

    it 'shows the button on the billing page only to people who can use it' do
      get better_together.billing_hub_path(locale:)
      expect(response.body).not_to include('billing-hub-portal-button')

      Pay::Customer.create!(owner: buyer, platform: host_platform, processor: 'fake', processor_id: 'cus_1', default: true)
      get better_together.billing_hub_path(locale:)
      expect(response.body).to include('billing-hub-portal-button', 'billing-hub-portal-hint')
    end
  end
end
