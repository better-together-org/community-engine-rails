# frozen_string_literal: true

require 'rails_helper'

# A subscription a processor renews shows on every subscription screen, and only cancel and resume act on it.
RSpec.describe 'Billing subscriptions renewed by a processor' do # rubocop:disable RSpec/DescribeClass
  include_context 'with subscription fixtures'
  include_context 'with processor subscriptions'
  include_context 'with billing switched on'

  let(:locale) { :en }
  let!(:term) { start_processor_subscription }
  let(:order) { BetterTogether::Billing::Order.find_by!(pay_subscription_id: term.pay_subscription_id) }

  # Pay calls the processor through its own client; core has no SDK, so the client is a double.
  def stub_processor_api(update: nil)
    subscriptions = double('subscriptions', update:) # rubocop:disable RSpec/VerifiedDoubles
    client = double('client', v1: double('v1', subscriptions:)) # rubocop:disable RSpec/VerifiedDoubles
    allow(Pay::Stripe).to receive(:client).and_return(client)
    subscriptions
  end

  describe 'the payer' do
    before { sign_in buyer_user }

    let(:resource) { BetterTogether::Billing::SubscriptionTerm.name.underscore.humanize }

    it 'sees it on the billing page' do
      get better_together.billing_hub_path(locale:)

      expect(response.body).to include(ActionView::RecordIdentifier.dom_id(term, :hub))
    end

    it 'sees it in the list and on its page, with the purchase order and no local-only forms' do
      get better_together.billing_subscriptions_path(locale:)
      expect(response.body).to include(ActionView::RecordIdentifier.dom_id(term))

      get better_together.billing_subscription_path(term, locale:)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('subscription-processor-renewed', 'subscription-purchase-order-link', 'subscription-cancel-btn')
      expect(response.body).not_to include('subscription-method-change', 'subscription-plan-change')
    end

    it 'cancels and resumes through Pay, at the processor' do
      ends_at = 1.month.from_now.change(usec: 0)
      subscriptions = stub_processor_api(update: Struct.new(:cancel_at, :status).new(ends_at.to_i, 'active'))

      patch better_together.cancel_billing_subscription_path(term, locale:)
      expect(term.pay_subscription.reload.ends_at).to eq(ends_at)

      patch better_together.resume_billing_subscription_path(term, locale:)
      expect(term.pay_subscription.reload.ends_at).to be_nil
      expect(subscriptions).to have_received(:update).twice
    end

    it 'says so when the processor fails' do
      stripe_error = stub_const('Stripe::StripeError', Class.new(StandardError))
      stub_processor_api.tap { |api| allow(api).to receive(:update).and_raise(stripe_error, 'secret detail') }

      patch better_together.cancel_billing_subscription_path(term, locale:)

      expect(flash[:alert]).to eq(I18n.t('better_together.billing.subscriptions.processor_error'))
    end

    it 'is refused a plan change' do
      post better_together.change_plan_billing_subscription_path(term, locale:), params: { plan_id: sub_plan.id }

      expect(flash[:error]).to eq(I18n.t('pundit.errors.change_plan', resource:))
      expect(term.reload.pending_plan_id).to be_nil
    end

    it 'is refused a method change' do
      patch better_together.change_method_billing_subscription_path(term, locale:), params: { payment_method: 'store_credit' }

      expect(flash[:error]).to eq(I18n.t('pundit.errors.change_method', resource:))
      expect(term.reload.payment_method).to eq('stripe')
    end
  end

  it 'lists a cash subscription beside it for the payer and the steward' do
    other_plan = create(:better_together_billing_plan, processor: nil, billing_interval: 'month', currency: 'USD',
                                                       accepted_payment_methods: %w[cash])
    cash = start_subscription(at: Time.current, plan: other_plan)
    ids = ->(*suffix) { [cash, term].map { |record| ActionView::RecordIdentifier.dom_id(record, *suffix) } }

    sign_in buyer_user
    get better_together.billing_hub_path(locale:)
    expect(response.body).to include(*ids.call(:hub))
    get better_together.billing_subscriptions_path(locale:)
    expect(response.body).to include(*ids.call)

    sign_in steward_user
    get better_together.billing_subscribers_path(locale:)
    expect(response.body).to include(*ids.call)
    get better_together.billing_subscriber_path(cash, locale:)
    expect(response.body).to include('subscriber-waive-btn', 'subscriber-extend-form')
  end

  describe 'a steward' do
    before { sign_in steward_user }

    it 'sees the subscriber in the list and on its page without the local-only actions' do
      get better_together.billing_subscribers_path(locale:)
      expect(response.body).to include(ActionView::RecordIdentifier.dom_id(term))

      get better_together.billing_subscriber_path(term, locale:)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('subscriber-processor-renewed', 'subscriber-purchase-order-link', 'subscriber-cancel-btn')
      expect(response.body).not_to include('subscriber-waive-btn', 'subscriber-price-btn', 'subscriber-extend-form')
    end

    it 'is refused waiving, more time and a price move' do
      reprice(sub_plan, 9900)

      patch better_together.waive_billing_subscriber_path(term, locale:)
      patch better_together.extend_grace_billing_subscriber_path(term, locale:), params: { days: 5 }
      patch better_together.move_to_current_price_billing_subscriber_path(term, locale:)

      expect(term.reload).to have_attributes(unit_amount_cents: 3000, grace_ends_at: nil)
      expect(term.periods).to be_empty
    end

    it 'is refused a price move by the service itself' do
      reprice(sub_plan, 9900)

      expect { BetterTogether::Billing::Subscriptions::MoveToCurrentPrice.call(term:) }
        .to raise_error(BetterTogether::Billing::Subscriptions::MoveToCurrentPrice::Refused, /not renewed/)
    end
  end
end
