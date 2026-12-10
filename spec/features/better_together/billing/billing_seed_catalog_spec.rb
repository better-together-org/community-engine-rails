# frozen_string_literal: true

require 'rails_helper'

# In a real browser, as a platform manager on the seed catalog: planting the draft purchase agreements, and a failure shown as a visible flash
# instead of a silent error.
RSpec.describe 'Billing seed catalog', :js, :no_auth, :skip_host_setup, retry: 0 do # rubocop:disable RSpec/DescribeClass
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with builtin billing processors'

  let(:host_platform) { configure_host_platform }
  let(:identifiers) { %w[subscription_agreement one_time_purchase_agreement offline_payment_terms] }
  let(:badge) { '.billing_purchase_agreements-status-badge' }

  before do
    Current.platform = host_platform
    host_platform.billing_agreement_requirements.destroy_all
    BetterTogether::Agreement.where(platform: host_platform, identifier: identifiers).destroy_all
    capybara_login_as_platform_manager
    visit better_together.seed_catalog_seeds_path(locale: I18n.default_locale)
  end

  after { Current.platform = nil }

  it 'plants the draft purchase agreements without any content agreement (E4, BF1)', :aggregate_failures do
    expect(page).to have_css(badge, text: I18n.t('seed_catalog.index.not_planted'), wait: 10)
    find('#plant-billing_purchase_agreements-btn').click

    expect(page).to have_css('.alert', text: I18n.t('seed_catalog.plant.success', category: 'Billing purchase agreements'), wait: 10)
    expect(page).to have_css(badge, text: I18n.t('seed_catalog.index.planted'))
    planted = BetterTogether::Agreement.where(platform: host_platform, identifier: identifiers)
    expect(planted.count).to eq(3)
    expect(planted.none?(&:lifecycle_state_active?)).to be(true)
  end

  it 'shows a visible flash when planting fails (BF1)', :aggregate_failures do
    invalid = BetterTogether::Agreement.new.tap { |agreement| agreement.errors.add(:base, 'The agreement could not be saved') }
    expect(page).to have_css(badge, text: I18n.t('seed_catalog.index.not_planted'), wait: 10)
    allow(BetterTogether::Billing::PurchaseAgreementSeeds).to receive(:call).and_raise(ActiveRecord::RecordInvalid.new(invalid))
    find('#plant-billing_purchase_agreements-btn').click

    reason = 'The agreement could not be saved'
    expect(page).to have_css('.alert', text: I18n.t('seed_catalog.plant.failed', reason:), wait: 10)
    expect(page).to have_css(badge, text: I18n.t('seed_catalog.index.not_planted'))
  end
end
