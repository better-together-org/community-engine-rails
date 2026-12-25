# frozen_string_literal: true

module BetterTogether
  module E2E
    # Billing steps through the screens only, so they work on any target: no database, no factories. They build on
    # BillingJourneyHelpers for the address, way-of-paying and agreement steps. A spec gets its accounts and names
    # from the world it includes.
    module BillingSteps
      include BetterTogether::BillingJourneyHelpers

      ORDER_NUMBER = /BT-[A-Z0-9]{8}/

      def sign_in_to_target(account)
        forget_session
        visit "/#{billing_locale}/users/sign-in"
        fill_in 'user[email]', with: account.email
        fill_in 'user[password]', with: account.password
        find('form#new_user [type=submit]').click
        expect(page).to have_no_css('form#new_user', wait: 20)
      end

      def forget_session
        Capybara.reset_session!
        page.driver.browser.manage.delete_all_cookies
      end

      # Jobs run inline locally; a live app has its own workers, which the reload below waits for.
      def with_jobs(&) = target.local? ? perform_enqueued_jobs(&) : yield

      def eventually_shows(path, text, within: 'main', tries: target.local? ? 3 : 12)
        tries.times do
          visit path
          return if page.has_css?(within, text:, wait: 5)

          sleep 2
        end
        expect(page).to have_css(within, text:)
      end

      def open_checkout_for(plan_name)
        visit_billing('catalog')
        card = find('article.billing-catalog-plan', text: plan_name, match: :first)
        card.find("a[href*='checkout'], [id^='buy_']", match: :first).click
        expect(page).to have_css('#billing-checkout-review-btn, #billing-checkout-address-form, #billing-checkout-form', wait: 20)
      end

      # Buys the plan as the signed-in member and returns the order's number and path.
      def buy_plan(plan_name, method, add_on: nil, parts: {})
        open_checkout_for(plan_name)
        tick_add_on(add_on) if add_on
        choose_billing_address(state: 'Newfoundland')
        choose_way_of_paying(method, parts) if method
        place_the_order
      end

      def tick_add_on(name)
        within('#billing-checkout-add-ons') { check name, allow_label_click: true }
        click_button 'billing-checkout-add-ons-btn'
        expect(page).to have_css('#billing-checkout-summary', text: name, wait: 20)
      end

      def place_the_order
        read_and_tick_all_agreements
        with_jobs do
          click_button 'billing-checkout-place-btn'
          expect(page).to have_current_path(%r{/billing/orders/}, wait: 30)
        end
        { number: find('main').text[ORDER_NUMBER], path: URI.parse(current_url).path }
      end

      # Waits for the claim to land, so that signing in as someone else does not race the request.
      def claim_sent_payment
        find("[id^='billing-offline-claim-btn']").click
        expect(page).to have_css("[id^='billing-offline-claimed-note']", wait: 20)
      end

      def open_sale(number)
        visit_billing('offline_payments')
        find('#billing-offline-queue tr', text: number).find("a[href*='/billing/sales/']").click
        expect(page).to have_current_path(%r{/billing/sales/}, wait: 20)
      end

      # The steward marks the money received; a cheque is then cleared as well.
      def confirm_payment(number, method)
        open_sale(number)
        sale = URI.parse(current_url).path
        settle_with("[id^='billing-offline-confirm-btn']")
        return unless method == 'cheque'

        visit sale
        settle_with("[id^='billing-offline-clear-btn']")
      end

      # Confirms a payment button and waits for it to go, with the jobs it queues run before moving on.
      def settle_with(selector)
        with_jobs do
          click_and_confirm(selector)
          expect(page).to have_no_css(selector, wait: 20)
          sleep 1 if target.local?
        end
      end

      def open_first_subscription
        visit_billing('subscriptions')
        find("main a[href*='/billing/subscriptions/']", match: :first).click
        expect(page).to have_css('#subscription-through', wait: 20)
        URI.parse(current_url).path
      end

      # Some buttons ask "are you sure?" and some do not; accept it when it comes.
      def click_and_confirm_if_asked(selector)
        accept_confirm(wait: 3) { find(selector).click }
      rescue Capybara::ModalNotFound
        nil
      end

      def expect_page_loads(path)
        visit path
        expect(page).to have_css('main', wait: 20)
        expect(page).to have_no_current_path(%r{/users/sign-in})
        expect(page).to have_no_text("We're sorry, but something went wrong")
      end
    end
  end
end
