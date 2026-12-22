# Billing browser coverage matrix

Every billing action a person can take in a browser, the feature spec that drives it, and the screenshots that
prove it. A row is **done** only when all three columns are filled: a browser-driven feature spec in
`spec/features/better_together/billing/`, a walk recorded, and the screenshots listed under "Shots" committed
under `docs/screenshots/billing/` (desktop and mobile, plain and annotated, opened and confirmed in frame).

Status key: `Y` done, `P` partly (named in the note), `-` not done. "Spec" names the file that drives the action
today; `TODO <area>` names the spec file this work adds. `A11y` means an axe scan only: the page is loaded but the
action is not driven, so it does not count as done.

Walked: the 2026-11-28 dev walk on the BTR dev app (cash, cheque, e-transfer, store credit, both cancels, refund
ask and approve) is marked `W`. Everything else is `-` until the new spec first passes.

Setup for every row comes from shared contexts in `spec/support/shared_contexts/billing_*.rb` and the journey
helpers in `spec/support/better_together/billing_journey_helpers.rb` (added by this work). A spec never builds
its own catalog, agreements, geography or tax by hand.

## A. Storefront and anonymous buyer

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| A1 | visitor | read the catalog list and plan detail | billing_buyer_account_spec, billing_public_and_configured_spec | - | - |
| A2 | visitor | see only listed plans; unlisted plan is a 404 | billing_public_and_configured_spec | - | - |
| A3 | visitor | pick a plan and be sent to sign in, then return to checkout | billing_buyer_account_spec | - | - |
| A4 | visitor | compare plans in one table (desktop, phone) | billing_catalog_compare_spec | - | - |
| A5 | buyer | choose between a plan's prices (monthly, yearly) | billing_price_choice_spec | - | - |
| A6 | visitor | read a product page and its prices | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| A7 | visitor | billing off: plain 404; steward sees the not-enabled page | billing_public_and_configured_spec | - | - |
| A8 | steward | mark a plan's or product's price primary (Make primary, Primary badge) | billing_primary_price_spec | - | docs_screenshots billing_primary_price (desktop, mobile) |

## B. Checkout

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| B1 | buyer | pay by cash, place order, see instructions | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| B2 | buyer | pay by cheque | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| B3 | buyer | pay by e-Transfer | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| B4 | buyer | pay in full by store credit | billing_credit_purchases_spec | W | docs_screenshots billing_credit_journeys |
| B5 | buyer | pay part by one method, the rest by another | billing_credit_purchases_spec | - | docs_screenshots billing_credit_journeys |
| B6 | buyer | free ($0) plan checks out with no method | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| B7 | buyer | type a new address, pick country and province | billing_buyer_account_spec, billing_typed_address_spec | W | - |
| B8 | buyer | see tax lines for the address (NL, QC, none) | billing_tax_display_spec | W | docs_screenshots billing_offline_journeys (nl, qc, none) |
| B9 | buyer | read and tick each agreement; box stays locked until read | checkout_agreement_modal_spec, checkout_agreement_ticks_spec, checkout_agreement_keyboard_spec, billing_buyer_journey_spec | W | - |
| B10 | buyer | add extras at checkout and see the total change | billing_product_checkout_spec | - | - |
| B11 | buyer | buy a product (one-off, top-up) | billing_product_checkout_spec | - | - |
| B12 | buyer | blocked from buying a plan already held | billing_duplicate_subscription_spec (BF3) | - | - |
| B13 | buyer | see only methods available to buyers | billing_buyer_methods_spec (BF4) | - | - |
| B14 | buyer | mixed order: recurring plan plus one-time product | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| B15 | steward | price entry offers only enabled currencies, defaulting to the primary | billing_plan_setup_spec | - | - |
| B16 | buyer | checkout sells the steward's primary price, not the oldest | billing_primary_price_spec | - | - |

## C. Buyer account

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| C1 | buyer | billing hub: plans, renewals, orders, credit, access | billing_pages_accessibility_spec (A11y) | W | - |
| C2 | buyer | order list, filter by year | billing_account_settings_spec | - | - |
| C3 | buyer | order detail: lines, payments, agreements | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| C4 | buyer | cancel an unpaid order | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| C5 | buyer | say "I sent it" on an offline payment | billing_offline_purchases_spec | - | docs_screenshots billing_offline_journeys (desktop, mobile) |
| C6 | buyer | add a payment to an unpaid order | billing_credit_purchases_spec | - | docs_screenshots billing_credit_journeys |
| C7 | buyer | download invoice and receipt PDFs (also regenerated in French) | billing_documents_spec | W | docs_screenshots billing_documents_journeys |
| C8 | buyer | email me this receipt again | billing_documents_spec | W | docs_screenshots billing_documents_journeys |
| C9 | buyer | subscriptions list and detail | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| C10 | buyer | cancel at period end, then resume | billing_buyer_account_spec | - | - |
| C11 | buyer | change plan from the next period; withdraw it | billing_buyer_account_spec | - | - |
| C12 | buyer | switch monthly to yearly on the same plan | billing_buyer_account_spec | - | - |
| C13 | buyer | change the renewal method | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| C14 | buyer | accept changed agreements on a live subscription, from the notice (processor and cash) | billing_lifecycle_spec, billing_terms_reacceptance_spec | W | docs_screenshots billing_subscriptions |
| C15 | buyer | pay a renewal invoice; steward records it | billing_renewal_spec | - | - |
| C16 | buyer | my access: entitlements and allowance use | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| C17 | buyer | store credit: lots, expiry, history | billing_credit_purchases_spec | W | docs_screenshots billing_credit_journeys |
| C18 | buyer | redeem a promotion code | billing_steward_setup_spec | W | docs_screenshots billing_steward_setup_journeys |
| C19 | buyer | billing addresses: add, make default | billing_account_settings_spec | - | - |
| C20 | buyer | notification preferences on and off | billing_account_settings_spec | - | - |
| C21 | buyer | ask for a refund; withdraw the request | billing_buyer_refunds_spec, billing_buyer_account_spec | W | - |
| C22 | buyer | read the refund policy in the modal before ticking | refund_policy_agreement_modal_spec | - | - |
| C23 | buyer | see what was refunded on the order and billing page | billing_buyer_refunds_spec | W | - |
| C24 | buyer | renewal reminder and receipt emails arrive | billing_documents_spec (receipt email), billing_renewal_spec (renewal reminder email) | W | - |

## D. Steward: offline payments and orders

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| D1 | steward | payments queue lists what waits for a human | billing_confirmations_spec (A11y) | W | - |
| D2 | steward | mark cash received (confirm prompt) | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D3 | steward | mark cheque received, then cleared | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D4 | steward | mark cheque bounced | billing_offline_purchases_spec | - | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D5 | steward | reject an e-Transfer with a reason the buyer sees | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D6 | steward | mark e-Transfer received | billing_offline_purchases_spec | - | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D7 | steward | cancel an order | billing_offline_purchases_spec | W | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D8 | steward | cancel after the buyer said "I sent it" | billing_offline_purchases_spec | - | docs_screenshots billing_offline_journeys (desktop, mobile) |
| D9 | steward | return payments on a sale | billing_sales_spec | W | docs_screenshots billing_sales_journeys |
| D10 | steward | sales list and sale detail | billing_sales_spec | W | docs_screenshots billing_sales_journeys |
| D11 | steward | record a refund on a sale (amount, confirm) | billing_confirmations_spec | - | - |
| D12 | steward | walk-up sale for a member | billing_sales_spec | W | docs_screenshots billing_sales_journeys |
| D13 | steward | walk-up sale for someone not on the platform | billing_sales_spec, walk_up_buyer_lookup_spec | W | docs_screenshots billing_sales_journeys |
| D14 | steward | approve a refund request | billing_sales_spec | W | docs_screenshots billing_sales_journeys |
| D15 | steward | decline a refund request with a note | billing_sales_spec | W | docs_screenshots billing_sales_journeys |
| D16 | steward | pending cash expires after its hold | billing_offline_purchases_spec | - | docs_screenshots billing_offline_journeys (desktop, mobile) |

## E. Steward: setup and catalog

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| E1 | steward | readiness checklist; reach an open storefront; steward menu | billing_public_and_configured_spec, steward_navigation_spec | - | - |
| E2 | steward | enable billing payment methods (cash, cheque, e-Transfer, store credit) | billing_steward_setup_spec | W | docs_screenshots billing_steward_setup_journeys |
| E3 | steward | edit a method's instructions; disable it | billing_steward_setup_spec | W | docs_screenshots billing_steward_setup_journeys |
| E4 | steward | seed catalog: plant demo plans, agreements, tax, geography | billing_seed_catalog_spec | W | - |
| BF1 | steward | plant draft agreements without the content agreement; a failure shows a visible flash (extends E4, E10) | billing_seed_catalog_spec | - | - |
| E5 | steward | create a free plan; create a paid plan | billing_plan_setup_spec | - | - |
| E6 | steward | edit a plan; list and unlist it | billing_plan_setup_spec | - | - |
| E7 | steward | add and edit a price; archive a price | billing_plan_price_entry_spec (edit only) | - | - |
| E8 | steward | create a product (one-off, top-up, extra) | billing_product_setup_spec | - | - |
| E9 | steward | add, edit, remove a grant (storage, feature, role) | billing_product_setup_spec | - | - |
| E10 | steward | purchase terms: draft, edit, make active | billing_agreements_spec (opens the draft to edit, saving an edit is not driven) | P | - |
| E11 | steward | plan or product sync with a processor | plan_form_lookups_spec | - | - |
| E12 | steward | tax registrations: add, edit | billing_steward_setup_spec | W | docs_screenshots billing_steward_setup_journeys |
| E13 | steward | create a promotion; activate and deactivate | billing_steward_setup_spec | W | docs_screenshots billing_steward_setup_journeys |
| E14 | steward | store credit lookup and grant (platform currency) | credit_person_lookup_spec, billing_credit_purchases_spec | W | docs_screenshots billing_credit_journeys |
| BF2 | steward | credit grant defaults to the platform currency and offers only enabled ones (extends E14, C17) | billing_credit_currency_spec | - | - |
| E17 | steward | enable currencies: multi-select of enabled currencies | billing_currencies_spec ('enables currencies, sets the default and shows them on the payment methods page') | - | - |
| E18 | steward | choose the primary currency | billing_currencies_spec (same example) | - | - |
| E19 | steward | removing a currency is refused while it is in use | billing_currencies_spec ('refuses to drop a currency that still has prices on sale') | - | - |
| E21 | steward | enable currencies, set the default, see them on the payment methods page | billing_currencies_spec | - | docs_screenshots billing_currencies |
| E20 | steward | readiness checklist warns when tax rates exist but no registration does; the warning does not block Ready; its link opens Tax Registrations | billing_public_and_configured_spec ('warns about a missing tax registration, links to it, and still says Ready') | - | dom contract file billing_readiness_tax_registration; docs/screenshots/{desktop,mobile}/billing_readiness_tax_registration.png |
| E15 | steward | allowances: view and edit | billing_lifecycle_spec | W | docs_screenshots billing_lifecycle_journeys |
| E16 | steward | notification and event log; replay an event | billing_events_spec | W | docs_screenshots billing_subscribers_events_journeys (billing_journey_events) |

## F. Steward: subscribers, reports, hosted

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| F1 | steward | subscribers list and detail | billing_pages_accessibility_spec (A11y) | - | - |
| F2 | steward | waive, extend grace, cancel, resume a subscriber | billing_subscribers_spec | W | docs_screenshots billing_subscribers_events_journeys (billing_journey_subscribers, billing_journey_subscriber) |
| F3 | steward | move a subscriber to the current price | billing_subscribers_spec | W | docs_screenshots billing_subscribers_events_journeys (billing_journey_subscriber) |
| F4 | steward | billing reports: create, download, delete | billing_reports_spec | W | docs_screenshots billing_tax_reports (billing_tax_reports_saved, billing_tax_reports_new) |
| F5 | steward | revenue and tax-by-rate charts render | billing_reports_spec | W | docs_screenshots billing_tax_reports (billing_tax_reports_charts) |
| F6 | steward | hosted billing: agree, enable | billing_hosted_spec | - | - |
| F7 | steward | hosting plan page; hosted platforms suspend and resume | billing_hosted_spec | - | - |
| F8 | buyer, steward | household or seat memberships (Stage 4 item 1a) | TODO household_memberships (planned only, not built) | - | - |
| F9a | steward | make a fixed-date price (one-time season, repeating); a past date is refused | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_price_form) |
| F9b | visitor | read "ends on" or "renews on" and the late-joiner price | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_catalog) |
| F9c | buyer | see the term and the first-term amount at checkout | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_checkout) |
| F9d | buyer | a season past its end date is not for sale | billing_fixed_date_terms_spec, fixed_date_terms_spec | - | - |
| F9e | buyer | a one-time season shows "ends on" and no cancel or resume | billing_fixed_date_renewal_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_subscription) |
| F9f | buyer | a yearly term shows its renewal day and keeps cancel | billing_fixed_date_renewal_spec | - | - |
| F9g | steward | the subscribers list and detail show season or yearly date | billing_fixed_date_renewal_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_subscriber) |
| F9h | buyer | engine: prorated and full first term, time zone, renewal, grace, lapse, same-date plan change | fixed_date_terms_spec, term_end_spec | - | - |
| F9i | buyer | a late purchase on a repeating price rolls into the next full term, or declines to; the steward picks full once or a share plus full | fixed_date_terms_spec, term_end_spec, fixed_date_screens_spec | - | docs_screenshots billing_fixed_date_journeys (billing_fixed_date_rollover) |

## G. Cross-cutting (each applies to every screen above)

| ID | Requirement | Spec | Status |
|---|---|---|---|
| G1 | Phone width (320 and 390) fits with no horizontal scroll | billing_mobile_width_spec, billing_screen_sweep_spec (every steward and buyer screen) | Y |
| G2 | WCAG 2.1 AA axe scan on every screen | per spec, billing_screen_sweep_spec | Y |
| G3 | Four locales render (en, es, fr, uk) | `bin/i18n`, billing_screen_sweep_spec (no missing translation, per locale) | Y |
| G4 | Stable DOM ids contract for each new view | spec/dom_contracts | P |
| G5 | Screenshots desktop and mobile, plain and annotated | spec/docs_screenshots | - |
| G6 | Billing off is inert; non-host platforms cannot sell | billing_public_and_configured_spec | Y |

## Routes

Every resource in `config/routes/billing.rb` and the rows that drive it. `bin/check_billing_matrix` fails if one is missing.

| Route | Rows |
|---|---|
| `plans`, `prices` | E5, E6, E7, A1, A5, A8, B16 |
| `currencies` | E21 |
| `products`, `grants` | E8, E9, A6 |
| `processor_options`, `processor_settings` | E2, E3, E11 |
| `orders`, `payments`, `claim`, `receipt`, `documents` | B1 to B3, C2 to C8 |
| `refund_requests`, `refund` | C21, D11, D14, D15 |
| `checkout` | B1 to B14 |
| `agreement_requirements` | E10 |
| `sales` | D9, D10 |
| `offline_payments`, `walk_up_sale` | D2 to D6, D12, D13, D16 |
| `people` | D13, E14 |
| `credit`, `credit_accounts`, `credit_grants` | B4, C17, E14 |
| `promotions`, `promotion_redemptions` | C18, E13 |
| `events` | E16 |
| `subscriptions`, `portal` | C9 to C15 |
| `subscribers` | F1 to F3 |
| `billing_addresses`, `notification_preferences` | C19, C20 |
| `hosted_billing`, `hosting_plan`, `hosted_platforms` | F6, F7 |
| `entitlements`, `allowances` | C16, E15 |
| `tax_registrations` | E12, B8 |
| `currencies` | E17 to E19 |
| `billing_reports`, `reports` | F4, F5 |

## Open findings from the 2026-11-28 walk

1. Orders showed no tax line: a setup gap, not a bug. The Canadian packet plants zones and rates but no tax registration; with a registration added, HST 15% and the registration number show. The shared context creates one.
2. Seed catalog "Plant" of agreements returned 422 silently when the steward lacked the content publishing agreement (fix in flight).
3. Credit grant currency defaulted to AUD (fix in flight).
4. Same plan could be bought twice (fix in flight).
5. Unavailable payment methods are shown to buyers (fix in flight).

## How a row is closed

1. Walk the action in the dev app or the spec's own browser run; open the screenshots.
2. Add or extend the feature spec using the shared context and helpers; the spec must fail if the action breaks.
3. Capture screenshots through the docs screenshots spec; commit the PNGs.
4. Change the row to `Y` with the spec file name; `bin/check_billing_matrix` (added by this work) fails the build if a
   row names a spec file that does not exist, a spec file is not named by any row, or a route in
   `config/routes/billing.rb` is named by no row.
