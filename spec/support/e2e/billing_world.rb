# frozen_string_literal: true

# What the billing browser suite runs against. Both give a spec `target`, `steward_account`, `buyer_account` and the
# names of the things on sale: `cash_plan`, `free_plan`, `other_plan` and `extra_name`.
RSpec.shared_context 'with the local billing e2e world' do
  include_context 'with a fully configured billing platform'
  include_context 'with billing extras'
  include ActiveJob::TestHelper

  let(:target) { BetterTogether::E2E::Target.current }
  let(:password) { 'SecureTest123!@#' }
  let(:steward_account) { BetterTogether::E2E::Target::Account.new(email: steward_user.email, password:, name: steward.name) }
  let(:buyer_account) { BetterTogether::E2E::Target::Account.new(email: buyer_user.email, password:, name: buyer.name) }
  let(:cash_plan) { 'Supporter' }
  let(:free_plan_name) { 'Free supporter' }
  let(:other_plan) { 'Patron' }
  let(:extra_name) { 'E2E extra' }

  before do
    create(:better_together_billing_plan, :unlinked, processor: nil, name: 'Patron', listed: true, amount_cents: 2500,
                                                     currency: 'CAD', billing_interval: 'month',
                                                     accepted_payment_methods: %w[cash cheque etransfer])
    create_extra(name: 'E2E extra', currency: 'CAD', amount_cents: 500, needs: :any_plan, listed: true)
  end
end

RSpec.shared_context 'with a live billing e2e world' do
  let(:target) { BetterTogether::E2E::Target.current }
  let(:steward_account) { target.steward }
  let(:buyer_account) { target.next_buyer }
  let(:cash_plan) { target.catalog(:cash_plan) }
  let(:free_plan_name) { target.catalog(:free_plan) }
  let(:other_plan) { target.catalog(:other_plan) }
  let(:extra_name) { target.catalog(:extra) }

  # Saved here, before the sessions are cleared below; otherwise a failure leaves only a blank page.
  after do |example|
    next unless example.exception

    base = BetterTogether::CapybaraFailureArtifacts.directory.join("live-#{BetterTogether::CapybaraFailureArtifacts.basename(example)}")
    %i[screenshot html].each { |kind| BetterTogether::CapybaraFailureArtifacts.save(page, base, kind) }
  end

  around do |example|
    run_server = Capybara.run_server
    app_host = Capybara.app_host
    Capybara.run_server = false
    Capybara.app_host = BetterTogether::E2E::Target.current.url
    example.run
  ensure
    Capybara.reset_sessions!
    Capybara.run_server = run_server
    Capybara.app_host = app_host
  end
end

# The tags every spec in spec/e2e carries, and the world chosen by E2E_TARGET_URL.
RSpec.shared_context 'with a billing e2e world' do
  include BetterTogether::CapybaraFeatureHelpers
  include BetterTogether::E2E::BillingSteps

  if BetterTogether::E2E::Target.current.local?
    include_context 'with the local billing e2e world'
  else
    include_context 'with a live billing e2e world'
  end
end
