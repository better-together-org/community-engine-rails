# frozen_string_literal: true

require 'rails_helper'

# Changed terms of a live subscription are asked for again, whoever renews it.
RSpec.describe 'Billing subscription terms to accept', :no_auth, :skip_host_setup do # rubocop:disable RSpec/DescribeClass
  include ActiveJob::TestHelper

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'
  include_context 'with processor subscriptions'

  let(:locale) { I18n.default_locale }
  let(:terms_service) { BetterTogether::Billing::Subscriptions::OutstandingTerms }
  let(:kind) { 'agreement_reacceptance_needed' }
  let(:agreement) { BetterTogether::Agreement.find_by!(platform: host_platform, identifier: 'subscription_agreement') }

  def receipts = BetterTogether::Billing::NotificationReceipt.where(recipient_id: buyer.id, kind:)

  def run_job(platform = host_platform) = BetterTogether::Billing::NotifyOutstandingTermsJob.perform_now(platform&.id)

  def pending_ids = terms_service.pending_ids(buyer, platform: host_platform)

  shared_examples 'a subscription whose terms changed' do
    before do
      term
      sign_in buyer_user
    end

    it 'asks for nothing while the accepted terms stand' do
      run_job
      get better_together.billing_subscription_path(term, locale:)

      expect(receipts).to be_empty
      expect(response.body).not_to include('billing-terms-notice', 'subscription-agreements-form')
    end

    it 'looks again when the agreement itself changes' do
      expect { change_subscription_agreement }
        .to have_enqueued_job(BetterTogether::Billing::NotifyOutstandingTermsJob).with(host_platform.id).at_least(:once)
    end

    it 'shows a notice on any page, and the form, until the payer accepts', :aggregate_failures do
      change_subscription_agreement

      get better_together.billing_hub_path(locale:)
      expect(response.body).to include('billing-terms-notice', better_together.billing_subscription_path(term, locale:))

      get better_together.billing_subscription_path(term, locale:)
      expect(response.body).to include('subscription-agreements-form', 'billing-agreement-view-subscription_agreement',
                                       'billing-agreement-accept-subscription_agreement')

      post better_together.accept_agreements_billing_subscription_path(term, locale:), params: { subscription_agreement: '1' }
      expect(agreement.reload.accepted_by?(buyer)).to be(true)
      expect(flash[:notice]).to eq(I18n.t('better_together.billing.subscriptions.terms_accepted'))
      expect(flash[:notice]).not_to include('invoice')

      get better_together.billing_hub_path(locale:)
      expect(response.body).not_to include('billing-terms-notice')
    end

    it 'leaves the subscription and its billing as they were' do
      before_change = term.pay_subscription.attributes
      change_subscription_agreement

      expect { run_job }.not_to(change { term.periods.count })
      expect(term.pay_subscription.reload.attributes).to eq(before_change)
    end

    it 'asks nothing while the subscription is set to end, and asks again once it is resumed', :aggregate_failures do
      BetterTogether::Billing::Subscriptions::Cancel.call(term:) if term.local?
      term.pay_subscription.update!(ends_at: 1.month.from_now) unless term.local?
      change_subscription_agreement

      perform_enqueued_jobs { run_job }
      get better_together.billing_hub_path(locale:)
      expect(receipts).to be_empty
      expect(response.body).not_to include('billing-terms-notice')

      term.local? ? BetterTogether::Billing::Subscriptions::Resume.call(term:) : term.pay_subscription.update!(ends_at: nil)
      perform_enqueued_jobs { run_job }
      get better_together.billing_hub_path(locale:)
      expect(receipts.count).to eq(1)
      expect(response.body).to include('billing-terms-notice')
    end

    it 'asks nothing of an ended subscription' do
      change_subscription_agreement
      term.pay_subscription.update!(status: 'canceled', ends_at: 1.minute.ago)

      run_job

      expect(receipts).to be_empty
      expect(pending_ids).to be_empty
    end
  end

  context 'when a processor renews it' do
    let(:term) { start_processor_subscription }

    it_behaves_like 'a subscription whose terms changed'
  end

  context 'when it is paid in cash' do
    let(:term) { start_subscription(at: Time.current) }

    it_behaves_like 'a subscription whose terms changed'
  end

  it 'tells a person once per agreement version, however many subscriptions it applies to' do
    start_processor_subscription
    other = create(:better_together_billing_plan, processor: nil, billing_interval: 'month', currency: 'USD',
                                                  accepted_payment_methods: %w[cash])
    start_subscription(at: Time.current, plan: other)
    change_subscription_agreement

    perform_enqueued_jobs { 2.times { run_job(nil) } }
    expect(receipts.count).to eq(1)

    agreement.reload.update!(title: 'Changed again')
    perform_enqueued_jobs { run_job }
    expect(receipts.count).to eq(2)
  end

  it 'is a notice that is always emailed' do
    expect(BetterTogether::Billing::Notifications::Catalog.critical?(kind)).to be(true)
  end

  it 'never lets another person accept for the payer' do
    term = start_processor_subscription
    change_subscription_agreement
    sign_in steward_user

    post better_together.accept_agreements_billing_subscription_path(term, locale:), params: { subscription_agreement: '1' }

    expect(response).to have_http_status(:not_found)
    expect(agreement.reload.accepted_by?(buyer)).to be(false)
  end
end
