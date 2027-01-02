# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as the buyer of a paid order: the invoice and receipt PDFs, making them again in another language,
# asking for the receipt to be emailed again, and the receipt email itself.
RSpec.describe 'Billing documents and receipt emails', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers
  include ActiveJob::TestHelper

  include_context 'with a fully configured billing platform'

  let!(:order) do
    clear_enqueued_jobs # setup queued membership mail; run only what the payment follows up
    placed = place_order(buyer:, purpose: 'subscription', payment_method: 'cash', tax_address: { country_iso: 'CA', region_code: 'NL' },
                         line_items: [{ purchasable: monthly_plan }])
    perform_enqueued_jobs do
      BetterTogether::Billing::OfflinePayments::Transition.receive(placed.offline_payments.first, by: steward)
      4.times { perform_enqueued_jobs }
    end
    placed.reload
  end

  it 'offers the invoice and receipt to download', :aggregate_failures do
    capybara_login_as_user
    visit_billing("orders/#{order.id}")
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(order, :documents)}", wait: 10)
    expect(page).to have_css('.billing-order-invoice-download')
    expect(page).to have_css('.billing-order-receipt-download')
    expect_axe_clean
  end

  it 'makes the documents again in another language', :aggregate_failures do
    capybara_login_as_user
    visit "/fr#{billing_path("orders/#{order.id}").delete_prefix("/#{I18n.default_locale}")}"
    click_and_run_jobs("##{ActionView::RecordIdentifier.dom_id(order, :regenerate_documents_submit)}", confirm: false)
    expect(page).to have_css('.alert', wait: 15)
    expect(order.reload.documents_locale).to eq('fr')
  end

  it 'emails the receipt again on request', :aggregate_failures do
    capybara_login_as_user
    visit_billing("orders/#{order.id}")
    expect do
      click_and_run_jobs('#billing-order-resend-receipt-btn', confirm: false)
      expect(page).to have_css('.alert', wait: 15)
    end.to(change { ActionMailer::Base.deliveries.count })
  end
end
