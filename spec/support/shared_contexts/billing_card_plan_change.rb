# frozen_string_literal: true

# A processor that can move a subscription's price, and a plan on it to move to. Include 'with subscription fixtures' and
# 'with processor subscriptions' first. Core has no processor SDK, so the adapter only records what it is asked.
RSpec.shared_context 'with card plan change' do
  let(:bigger) do
    create(:better_together_billing_plan, name: 'Supporter', processor: 'stripe', processor_price_id: 'price_2',
                                          processor_product_id: 'prod_2', billing_interval: 'month', amount_cents: 5000,
                                          currency: 'USD', listed: true)
  end
  let(:term) { start_processor_subscription }
  let(:card_adapter) do
    Class.new(BetterTogether::Billing::ProcessorAdapter) do
      def processor_name = 'stripe'
      def capabilities = %i[subscription_price_change]
      def change_subscription_price(**) = true # rubocop:disable Naming/PredicateMethod
    end.new
  end

  before do
    sub_plan.update_columns(processor: 'stripe', processor_product_id: 'prod_1') # rubocop:disable Rails/SkipsModelValidations
    sub_plan.current_price.update_columns(processor_price_id: 'price_1') # rubocop:disable Rails/SkipsModelValidations
    bigger.current_price.update_columns(processor_price_id: 'price_2') # rubocop:disable Rails/SkipsModelValidations
    term
    allow(card_adapter).to receive(:change_subscription_price).and_call_original
    # Installed for this example only, so nothing leaks into the process-wide registry.
    allow(BetterTogether::Billing).to receive(:processor_names).and_return(BetterTogether::Billing.processor_names | %i[stripe])
    allow(BetterTogether::Billing).to receive(:processor_adapter).and_call_original
    allow(BetterTogether::Billing).to receive(:processor_adapter).with('stripe').and_return(card_adapter)
    allow(BetterTogether::Billing::Configuration).to receive(:context_for).and_return(double) # rubocop:disable RSpec/VerifiedDoubles
  end
end
