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
        open_sign_in
        fill_in 'user[email]', with: account.email
        fill_in 'user[password]', with: account.password
        find('form#new_user [type=submit]').click
        expect(page).to have_no_css('form#new_user', wait: 20)
      end

      # A request still in flight can write the old session back, so try until the sign-in form shows.
      def open_sign_in
        3.times do
          forget_session
          visit "/#{billing_locale}/users/sign-in"
          return if page.has_css?('form#new_user', wait: 5)

          page.driver.browser.manage.delete_all_cookies
        end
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

      # The place pickers load their options over the network and a click can miss; pick again until one sticks.
      def pick_geography(level, name, prefix: 'billing_address')
        return super unless prefix == 'billing_address'

        picked = "input[name='billing_address[#{level}_id]'][value]:not([value=''])"
        3.times do
          super
          break if page.has_css?(picked, visible: :all, wait: 4)
        rescue Capybara::ElementNotFound
          find('body').send_keys(:escape)
        end
      end

      # Agreements accepted before show no checkbox, so only the ones still to accept are read.
      def agreement_identifiers
        page.all('#billing-agreement-review input.agreement-checkbox', visible: :all).map { |box| box['data-agreement-identifier'] }
      end

      # Opens a plan's or product's own page (where its grants are) from the steward's list, and returns its path.
      # rubocop:disable-next Metrics/AbcSize -- one step as a person does it
      def open_record(kind, name)
        visit_billing(kind)
        row = find("#billing-#{kind}-table tr", text: name)
        paths = row.all('a').map { |link| URI.parse(link[:href]).path }
        visit(paths.find { |path| record_path?(path, kind) })
        expect(page).to have_css("[id^='grants_list'], [id^='grants_empty']", wait: 20)
        URI.parse(current_url).path
      end

      # The steward, already signed in, gives a member store credit in Canadian dollars.
      def grant_credit_to(member, amount)
        visit_billing('credit_accounts')
        find('#billing-credit-lookup-form .ss-main', wait: 20).click
        find('.ss-content .ss-search input').set(member.name)
        find('.ss-content .ss-option', text: member.name, match: :first, wait: 20).click
        click_button 'billing-credit-lookup-btn'
        fill_in 'billing-credit-grant-amount', with: amount
        find('#billing-credit-grant-currency').find('option[value="CAD"]').select_option
        fill_in 'billing-credit-grant-note', with: 'E2E grant'
        click_and_confirm_if_asked('#billing-credit-grant-btn')
        expect_notice
      end

      def record_path?(path, kind)
        path.match?(%r{/billing/#{kind}/[^/]+\z}) && !path.end_with?('/new')
      end

      def unique(label) = "E2E #{label} #{SecureRandom.hex(3)}"

      # Waits for the page to say an action worked, and fails with what it said if it did not.
      def expect_notice
        expect(page).to have_css('.alert', text: /\S/, wait: 20)
        expect(page).to have_no_css('.alert-danger')
      end

      # A member buys with cash and the steward takes the money. Ends signed in as the steward.
      def pay_by_cash(member, plan_name, add_on: nil)
        sign_in_to_target(member)
        order = buy_plan(plan_name, 'cash', add_on:)
        sign_in_to_target(steward_account)
        confirm_payment(order[:number], 'cash')
        order
      end

      # Follows a download link in the signed-in browser and returns what kind of file came back.
      def fetch_download(selector)
        href = find(selector, match: :first)[:href]
        page.evaluate_async_script(<<~JS, href)
          const [url, done] = arguments;
          fetch(url, { credentials: 'include' }).then(async (response) => {
            const bytes = new Uint8Array(await response.arrayBuffer());
            done([response.status, String.fromCharCode(...bytes.slice(0, 4))]);
          }).catch((error) => done([0, String(error)]));
        JS
      end

      # Creates a plan through the steward's form and returns its name.
      # rubocop:disable-next Metrics/AbcSize -- one step as a person does it
      def create_plan(amount:, listed: true)
        name = unique(amount.to_i.zero? ? 'free plan' : 'plan')
        visit_billing('plans/new')
        fill_in 'billing_plan[identifier]', with: name.parameterize
        find('[id$="-name_en"]', match: :first).set(name)
        choose_billing_interval('month')
        fill_in 'billing_plan_amount', with: amount
        check 'billing-plan-payment-method-cash' unless amount.to_i.zero?
        listed ? check('billing_plan_listed') : uncheck('billing_plan_listed')
        click_button 'billing-plan-submit'
        expect_notice
        name
      end

      # The interval list reloads as it opens and can close under a click, so the choice is set on the control.
      def choose_billing_interval(value)
        expect(page).to have_css('#billing-plan-interval-select .ss-main', wait: 20)
        page.execute_script(<<~JS, value)
          const select = document.getElementById('billing_plan_billing_interval');
          const control = window.Stimulus.getControllerForElementAndIdentifier(select, 'better_together--slim-select');
          control.slimSelect.setData([{ text: arguments[0], value: arguments[0] }]);
          control.slimSelect.setSelected(arguments[0]);
        JS
        expect(page).to have_css("#billing_plan_billing_interval option[value='#{value}']:checked", visible: :all)
      end

      def open_plan(name)
        visit_billing('plans')
        find('#billing-plans-table tr', text: name).find('a', match: :first).click
        expect(page).to have_css('main', text: name, wait: 20)
      end

      def open_plan_for_editing(name)
        open_plan(name)
        find("a[href*='/billing/plans/'][href$='/edit']", match: :first).click unless page.has_css?('#billing-plan-form', wait: 2)
        expect(page).to have_css('#billing-plan-form', wait: 20)
      end

      def unlist_plan(name)
        open_plan_for_editing(name)
        uncheck 'billing_plan_listed'
        click_button 'billing-plan-submit'
        expect_notice
      end

      def visit_catalog_signed_out
        forget_session
        visit_billing('catalog')
        expect(page).to have_css('main', wait: 20)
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
