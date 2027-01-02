# frozen_string_literal: true

require 'rails_helper'

# A steward retries a product's push to its payment processor from the product page; nobody else can.
RSpec.describe 'Billing product sync' do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  include_context 'with entitlement fixtures'
  include_context 'with billing switched on'

  let(:locale) { I18n.default_locale }
  let!(:product) { create(:better_together_billing_product, platform: host_platform, processor: nil) }

  it 'tells a steward the processor cannot sync a product that has none' do
    sign_in steward_user

    post "/#{locale}/billing/products/#{product.id}/sync"

    expect(response).to redirect_to("/#{locale}/billing/products/#{product.id}")
    expect(flash[:alert]).to be_present
  end

  it 'queues a push for a steward when the processor can sync it' do
    sign_in steward_user
    allow_any_instance_of(BetterTogether::Billing::Product).to receive(:sync_supported?).and_return(true) # rubocop:disable RSpec/AnyInstance

    expect { post "/#{locale}/billing/products/#{product.id}/sync" }.to have_enqueued_job(BetterTogether::Billing::SyncProductJob).with(product.id)
    expect(product.reload.sync_status).to eq('pending')
  end

  it 'refuses a signed-in buyer' do
    sign_in find_or_create_test_user('user@example.test')

    post "/#{locale}/billing/products/#{product.id}/sync"

    expect(response).to have_http_status(:not_found).or have_http_status(:redirect)
    expect(BetterTogether::Billing::SyncProductJob).not_to have_been_enqueued
  end
end
