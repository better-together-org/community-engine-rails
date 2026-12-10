# frozen_string_literal: true

require 'rails_helper'

# Not run in normal CI (needs RUN_DOCS_SCREENSHOTS=1 and a browser):
#   bin/dc-run bash -c 'RUN_DOCS_SCREENSHOTS=1 bundle exec prspec spec/docs_screenshots/better_together/billing_fixed_date_journeys_spec.rb'
# The identifiers it targets are locked by spec/dom_contracts/billing_fixed_date_prices_spec.rb and billing_fixed_date_checkout_spec.rb.
# rubocop:disable-next RSpec/NoExpectationExample, Metrics/AbcSize, Metrics/MethodLength, Layout/LineLength
RSpec.describe 'Documentation screenshots for terms that end on a date', # rubocop:disable RSpec/SpecFilePathSuffix
               :docs_screenshot,
               :js,
               :skip_host_setup,
               retry: 0,
               type: :feature do
  include BetterTogether::CapybaraFeatureHelpers

  include_context 'with subscription fixtures'
  include_context 'with billing switched on'

  let(:plan) do
    create(:better_together_billing_plan, processor: nil, processor_price_id: nil, processor_product_id: nil, billing_interval: 'month',
                                          amount_cents: 3000, currency: 'USD', accepted_payment_methods: %w[cash], grace_days: 7,
                                          listed: true, name: 'Garden membership')
  end
  let!(:season) do
    create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                           term_starts_on: Time.zone.today - 60, term_ends_on: Time.zone.today + 90, term_repeats: false,
                                           amount_cents: 9200, label: 'Summer season')
  end
  let!(:yearly) do
    create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                           term_ends_on: Time.zone.today + 150, term_repeats: true, amount_cents: 36_500, label: 'Yearly')
  end

  before do
    skip 'Set RUN_DOCS_SCREENSHOTS=1 to generate documentation screenshots.' unless ENV['RUN_DOCS_SCREENSHOTS'] == '1'

    Current.platform = host_platform
    host_platform.update!(feature_gate_rollouts: { 'billing_fixed_date_terms' => 'stable' })
  end

  after { Current.platform = nil }

  # One surface, four captures: annotated and plain, each on desktop and mobile (device: :both).
  def capture_both(slug, path:, selector:, title:, bullet:)
    %w[annotated plain].each do |style|
      annotated = style == 'annotated'
      BetterTogether::CapybaraScreenshotEngine.capture(
        annotated ? slug : "#{slug}_plain", device: :both,
                                            metadata: { locale: I18n.default_locale, role: 'platform_manager', feature_set: 'billing_fixed_date_terms',
                                                        flow: annotated ? slug : "#{slug}_plain", source_spec: self.class.metadata[:file_path] },
                                            callouts: annotated ? [{ id: slug, selector:, title:, bullets: [bullet] }] : [],
                                            narrative: { title:, audience: %w[end_user platform_organizer], journey_step: bullet, callouts: [],
                                                         accessibility_notes: 'Every field has a visible label; the notes are plain text beside the price.' }
      ) do
        capybara_login_as_platform_manager
        visit "/#{I18n.default_locale}#{path.respond_to?(:call) ? path.call : path}"
        expect(page).to have_css(selector)
        page.execute_script("document.querySelector(#{selector.to_json}).scrollIntoView({block: 'center'})")
      end
    end
  end

  def manager_term
    person = BetterTogether::User.find_by!(email: 'manager@example.test').person
    order = place_order(buyer: person, purpose: 'subscription', payment_method: 'cash', line_items: [{ purchasable: season }])
    pay_manually(order)
    follow_up
    order.reload.subject
  end

  it 'captures the price form with the date fields' do
    capture_both('billing_fixed_date_price_form', path: "/billing/products/#{plan.id}/prices/new", selector: '#price-term-end-fields',
                                                  title: 'When the term ends', bullet: 'A steward sets an end date, whether it repeats, and what a late joiner pays.')
  end

  it 'captures the plan page with its season and yearly term notes' do
    capture_both('billing_fixed_date_catalog', path: "/billing/catalog/#{plan.id}", selector: "##{ActionView::RecordIdentifier.dom_id(season, :term_note)}",
                                               title: 'The term note', bullet: 'Each price says when it ends or renews and what joining today costs.')
  end

  it 'captures checkout with the first-term amount' do
    capture_both('billing_fixed_date_checkout', path: "/billing/checkout/new?price_id=#{season.id}", selector: '#checkout-term-note',
                                                title: 'The term at checkout', bullet: 'The buyer sees when the term ends and the amount due now, before paying.')
  end

  it 'captures the roll-over choice at checkout' do
    rolling = create(:better_together_billing_price, product: plan, platform: host_platform, currency: 'USD', term_end_kind: 'fixed_date',
                                                     term_ends_on: Time.zone.today + 40, term_repeats: true, amount_cents: 36_500,
                                                     short_first_term: 'rollover_full', min_days_left: 92, label: 'Calendar year')
    capture_both('billing_fixed_date_rollover', path: "/billing/checkout/new?price_id=#{rolling.id}", selector: '#checkout-rollover-choice',
                                                title: 'Joining late', bullet: 'A buyer late in the term can take the rest of it plus the whole next term, or only the rest.')
  end

  it 'captures the subscription page of a season' do
    term = manager_term
    capture_both('billing_fixed_date_subscription', path: "/billing/subscriptions/#{term.id}", selector: '#subscription-term-ends',
                                                    title: 'When the season ends', bullet: 'A one-time season shows its end date and has no cancel button.')
  end

  it 'captures the subscriber page of a season' do
    term = manager_term
    capture_both('billing_fixed_date_subscriber', path: "/billing/subscribers/#{term.id}", selector: '#subscriber-term-ends',
                                                  title: 'The steward view', bullet: 'The steward sees the same end date on the subscriber page.')
  end
end
