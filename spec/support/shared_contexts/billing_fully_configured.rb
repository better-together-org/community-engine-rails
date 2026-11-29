# frozen_string_literal: true

# A host platform a browser can buy from, set up the way a steward sets it up: billing on, cash, cheque, e-Transfer
# and store credit enabled and acknowledged, Canadian geography and tax (a registration too, since the packet
# plants zones and rates only), the purchase agreements in force, and a small catalog. The buyer is
# user@example.test and the steward is manager@example.test, the accounts the Capybara login helpers sign in.
RSpec.shared_context 'with a fully configured billing platform' do
  include_context 'with orders fixtures'
  include_context 'with builtin billing processors'
  include_context 'with billing switched on'
  include BetterTogether::BillingAddressHelpers

  let(:buyer_user) { find_or_create_test_user(BetterTogether::BillingJourneyHelpers::BUYER_EMAIL) }
  let(:buyer) { buyer_user.person }
  let(:steward_user) { find_or_create_test_user(BetterTogether::BillingJourneyHelpers::STEWARD_EMAIL, nil, :platform_manager) }
  let(:steward) { steward_user.person }

  let!(:free_plan) do
    create(:better_together_billing_plan, :unlinked, processor: nil, name: 'Free supporter', listed: true, amount_cents: 0, currency: 'CAD',
                                                     accepted_payment_methods: [])
  end
  let!(:monthly_plan) do
    create(:better_together_billing_plan, :unlinked, processor: nil, name: 'Supporter', listed: true, amount_cents: 1000, currency: 'CAD',
                                                     billing_interval: 'month', accepted_payment_methods: %w[cash cheque etransfer store_credit])
  end
  let!(:yearly_price) do
    create(:better_together_billing_price, product: monthly_plan, platform: host_platform, kind: 'recurring', interval: 'year',
                                           currency: 'CAD', amount_cents: 10_000)
  end
  # The steward's choice, made explicit: the plan is offered monthly, with the yearly price as the other option.
  let!(:monthly_price) { monthly_plan.current_price.tap(&:make_primary!) }
  let!(:guide_product) do
    create(:better_together_billing_product, platform: host_platform, processor: nil, name: 'Printed guide', listed: true)
  end
  let!(:guide_price) do
    create(:better_together_billing_price, product: guide_product, platform: host_platform, currency: 'CAD', amount_cents: 1500)
  end
  let!(:extra_product) { create(:better_together_billing_product, platform: host_platform, processor: nil, name: 'Storage top-up') }
  let!(:extra_price) do
    create(:better_together_billing_price, product: extra_product, platform: host_platform, currency: 'CAD', amount_cents: 500)
  end

  before do
    Current.platform = host_platform
    steward
    buyer
    configure_billing_methods
    plant_canadian_tax
    purchase_agreements_for(host_platform)
    activate_membership_for(buyer)
  end

  after { Current.platform = nil }

  # Cash, cheque and e-Transfer need instructions; store credit needs only to be on. Safe to run twice.
  def configure_billing_methods
    details = { 'cash' => { 'instructions' => 'At the hall' }, 'cheque' => { 'payee_name' => 'Alex Seller', 'address' => '4711 Harbour Road' },
                'etransfer' => { 'recipient_email' => 'alex@example.test' }, 'store_credit' => {} }
    details.each do |method, settings|
      host_platform.billing_processor_settings.find_or_create_by!(processor: method) do |setting|
        setting.assign_attributes(enabled: true, acknowledge: true, settings:, purposes: %w[subscription one_time ticket exchange])
      end
    end
  end

  # Geography first (zones tie to its rows), then the packet, then the registration that makes the platform collect.
  def plant_canadian_tax
    %w[AB BC MB NB NL NS NT NU ON PE QC SK YT].each { |region| tax_geography_state('CA', region) }
    # The pickers search by name, so the two a journey chooses carry real ones.
    tax_geography_country('CA').update!(name: 'Canada')
    { 'NL' => 'Newfoundland and Labrador', 'QC' => 'Quebec' }.each { |region, name| tax_geography_state('CA', region).update!(name:) }
    BetterTogether::Billing::Tax::Seeds::Planter.call(platform: host_platform, identifier: 'billing_tax_canada')
    host_platform.billing_tax_registrations.find_or_create_by!(country_iso: 'CA', registration_number: '123456789RT0001') do |registration|
      registration.assign_attributes(status: 'registered', effective_from: 1.year.ago)
    end
  end

  def activate_membership_for(person)
    membership = host_platform.person_platform_memberships.find_or_initialize_by(member: person)
    membership.role ||= BetterTogether::Role.find_by(identifier: 'community_member') ||
                        create(:better_together_role, :platform_role, identifier: 'community_member', name: 'Community member')
    membership.update!(status: 'active')
  end

  def give_buyer_credit(cents, currency: 'CAD')
    BetterTogether::Billing::Credit::Grant.call(platform: host_platform, holder: buyer, amount_cents: cents, currency:,
                                                origin: 'steward_grant', actor: steward, idempotency_key: SecureRandom.uuid)
  end
end
