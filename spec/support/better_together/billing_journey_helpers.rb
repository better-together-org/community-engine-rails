# frozen_string_literal: true

module BetterTogether
  # The browser steps every billing journey spec repeats: who is signed in, the agreement reader, the address
  # pickers, the checkout form, confirm prompts and screenshots. A spec calls these, never its own copy.
  # Needs Capybara and BetterTogether::CapybaraFeatureHelpers; pairs with 'with a fully configured billing platform'.
  module BillingJourneyHelpers
    BUYER_EMAIL = 'user@example.test'
    STEWARD_EMAIL = 'manager@example.test'

    def billing_locale = I18n.default_locale

    def billing_path(tail = nil) = ['', billing_locale, 'billing', tail].compact.join('/')

    def visit_billing(tail = nil) = visit(billing_path(tail))

    # Ends the current session and signs in as :buyer or :steward.
    def sign_in_as(role)
      Capybara.reset_session!
      page.driver.browser.manage.delete_all_cookies
      @capybara_signed_in_user_email = nil
      role == :steward ? capybara_login_as_platform_manager : capybara_login_as_user
    end

    # Waits for a record's status to change after a click queued the work.
    def wait_for_status(record, status)
      Timeout.timeout(15) { sleep 0.2 until record.reload.status == status }
    rescue Timeout::Error
      expect(record.reload.status).to eq(status)
    end

    # The buyer buys the monthly plan by cash and the steward confirms the payment, which starts the subscription.
    # Ends signed in as the buyer; a block runs after checkout, before the steward confirms.
    def activate_subscription
      capybara_login_as_user
      order = place_checkout('cash', target: monthly_plan)
      yield if block_given?
      sign_in_as(:steward)
      visit_billing("sales/#{order.id}")
      click_and_run_jobs("#billing-offline-confirm-btn-#{order.offline_payments.first.id}")
      wait_for_status(order, 'paid')
      sign_in_as(:buyer)
      order
    end

    # Clicks a button that asks "are you sure?" and accepts the prompt.
    def click_and_confirm(selector)
      accept_confirm { find(selector).click }
    end

    # Runs the jobs a click queues (a paid order starts its subscription), then waits for the page to settle.
    def click_and_run_jobs(selector, confirm: true)
      perform_enqueued_jobs do
        confirm ? click_and_confirm(selector) : find(selector).click
        expect(page).to have_css('.alert', wait: 15)
        sleep 1
      end
    end

    # Picks a country or state from a SlimSelect that sits above a hidden id field.
    def pick_geography(level, name, prefix: 'billing_address')
      select = find("##{prefix}_#{level}_select", visible: :all, wait: 10)
      expect(select['data-id'].to_s).not_to be_empty
      select.find(:xpath, '..').find('.ss-main', wait: 10).click
      content = "div.ss-content[data-id='#{select['data-id']}']"
      find("#{content} .ss-search input", visible: :all, wait: 10).set(name)
      find("#{content} .ss-option", text: /#{Regexp.escape(name)}/i, match: :first, wait: 10).click
    end

    def type_billing_address(line1: '1 Water St', postal_code: 'A1C 1A1', country: 'Canada', state: 'Newfoundland and Labrador')
      fill_in 'billing-checkout-address-line1', with: line1
      fill_in 'billing-checkout-address-postal-code', with: postal_code
      pick_geography(:country, country)
      pick_geography(:state, state)
      %w[country state].each do |level|
        expect(page).to have_css("input[name='billing_address[#{level}_id]'][value]:not([value=''])", visible: :all, wait: 10)
      end
    end

    def agreement_identifiers
      page.all('#billing-agreement-review .agreement-modal-link').map { |link| link[:id].delete_prefix('billing-agreement-view-') }
    end

    # Reads and ticks each agreement named (by default every one on the checkout page).
    def read_and_tick_all_agreements(identifiers = agreement_identifiers) # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
      identifiers.each do |identifier|
        find("#billing-agreement-view-#{identifier}").click
        expect(page).to have_css('#agreementModal.show #agreement_modal_frame', wait: 10)
        page.execute_script(<<~JS)
          const body = document.getElementById('agreement_modal_frame').closest('.modal-body');
          body.scrollTop = body.scrollHeight;
          body.dispatchEvent(new Event('scroll', { bubbles: true }));
        JS
        box = "#billing-agreement-accept-#{identifier}"
        expect(page).to have_css("#{box}[data-better-together-agreement-enabled='true']", visible: :all, wait: 10)
        sleep 0.5
        find('#agreementModal .modal-footer [data-bs-dismiss="modal"]').click
        expect(page).to have_no_css('#agreementModal.show', wait: 10)
        find(box).click
      end
    end

    # Drives checkout as the signed-in buyer: the address (a saved one, or typed when none is saved), the way of
    # paying, the agreements, then Place order. Returns the order it made.
    def place_checkout(method, target: nil, parts: {}, **address) # rubocop:disable Metrics/AbcSize
      visit(checkout_path(target, nil))
      choose_billing_address(**address)
      choose_way_of_paying(method, parts) if method
      read_and_tick_all_agreements
      before = BetterTogether::Billing::Order.maximum(:created_at)
      click_button 'billing-checkout-place-btn'
      expect(page).to have_current_path(%r{/billing/orders/}, wait: 15), -> { page.find('main').text.first(900) }
      orders = BetterTogether::Billing::Order.order(:created_at)
      before ? orders.where(created_at: (before + 1.microsecond)..).last : orders.last
    end

    # The first step: a saved address stays selected, or one is typed when none is saved. A free order has no such step.
    def choose_billing_address(**address)
      continue_from_review
      return unless page.has_css?('#billing-checkout-address-form', wait: 5)

      type_billing_address(**address) if page.has_css?('#billing-checkout-new-address', wait: 1)
      click_button 'billing-checkout-address-btn'
      expect(page).to have_css('#billing-checkout-method-form, #billing-checkout-form', wait: 10), -> { page.find('main').text.first(700) }
    end

    # The review step ends with a button to the billing address step. A free order has none.
    def continue_from_review
      click_button 'billing-checkout-review-btn' if page.has_css?('#billing-checkout-review-btn', wait: 3)
    end

    def choose_way_of_paying(method, parts)
      find("#billing-checkout-method-#{method}").click
      parts.each { |part, amount| fill_in "billing-checkout-part-#{part}", with: amount }
      click_button 'billing-checkout-continue-btn'
      expect(page).to have_css('#billing-checkout-form', wait: 10)
    end

    def checkout_path(target, method)
      key = target.is_a?(BetterTogether::Billing::Price) ? "price_id=#{target.id}" : "plan_id=#{target&.id}"
      ["#{billing_path('checkout/new')}?#{key}", method && "payment_method=#{method}"].compact.join('&')
    end

    # Nothing runs off the screen: the page does not scroll sideways at the current width.
    def expect_fits_viewport(selector = 'main') # rubocop:disable Metrics/AbcSize
      result = page.evaluate_script(<<~JS)
        (function () {
          var edge = document.documentElement.clientWidth + 0.5;
          var wide = Array.prototype.filter.call(document.querySelectorAll(#{selector.to_json} + ', ' + #{selector.to_json} + ' *'), function (el) {
            return el.getBoundingClientRect().right > edge && !el.closest('.table-responsive');
          }).slice(0, 5).map(function (el) { return el.tagName + (el.id ? '#' + el.id : ''); });
          return { scroll: document.documentElement.scrollWidth, client: document.documentElement.clientWidth, wide: wide };
        })()
      JS
      expect(result['scroll']).to be <= result['client'], "page scrolls sideways (#{result['scroll']} > #{result['client']})"
      expect(result['wide']).to be_empty, "past the right edge: #{result['wide'].join(', ')}"
    end

    def expect_axe_clean(within: 'main')
      expect(page).to be_axe_clean.within(within).according_to(:wcag2a, :wcag2aa, :wcag21a, :wcag21aa).skipping('region')
    end

    # One documentation screenshot, desktop and phone, plain and annotated, with the target scrolled into frame.
    # The block signs in and visits the page; the target is checked to be on the page before the shot.
    def capture_billing_shot(name, target:, title:, bullet:, metadata: {}, &setup)
      BetterTogether::CapybaraScreenshotEngine.capture(
        name, device: :both, metadata: { locale: billing_locale, feature_set: 'billing', flow: name,
                                         source_spec: self.class.metadata[:file_path] }.merge(metadata),
              callouts: [{ id: name, selector: target, title:, avoid_container_selector: 'main', bullets: [bullet] }]
      ) do
        instance_exec(&setup)
        expect(page).to have_css(target)
        scroll_to(find(target), align: :center)
        expect_fits_viewport(target)
      end
    end
  end
end

RSpec.configure { |config| config.include BetterTogether::BillingJourneyHelpers, type: :feature }
