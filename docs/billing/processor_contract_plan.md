# Processor contract: Stripe first, PayPal second

This is the plan for making the Stripe extension gem (`better_together-stripe`, module
`BetterTogether::Billing::Stripe`) fit Community Engine billing cleanly, and an
early look at PayPal through Braintree. It covers what Pay 13.4.1 gives us, where it does and does
not match the contract in [processor-adapters.md](processor-adapters.md), what is already built in
this change, and the order of work for the gems.

The Stripe and PayPal gems are not part of MVP 1. MVP 1 sells with offline methods only. This plan
makes sure the contract is ready when the Stripe gem starts, and that the first gem cannot quietly
bend the contract in a way PayPal then cannot follow.

## What this change builds now

1. A written contract (the existing adapter doc, plus this plan).
2. A shared test suite, `lib/better_together/billing/rspec.rb`. A processor gem requires it and runs
   the same checks against its own adapter: contract check, capability keywords, refusing what it
   does not advertise, webhook shape, redaction, and idempotent event processing. It runs today
   against the fake adapter (`processor_adapter_conformance_spec.rb`).
3. A readiness check, "processor installed". If a payment method is switched on, or a listed item
   names a processor, and no adapter is installed for it, the steward sees it on the readiness
   checklist, not at the buyer's checkout.

## How Pay 13.4.1 meets the contract

| Contract need | What Pay gives | Fit |
| --- | --- | --- |
| Verify the webhook signature | Pay verifies it in its own controller before our code runs. Several signing secrets are accepted, so rotation is safe. | Good |
| Event id, type, account | Stripe: a `Stripe::Event` with `id`, `type`, `account`, `livemode`, `created`. | Good |
| Test events | Stripe test events are dropped unless `Pay::Stripe.webhook_receive_test_events` is on. | Needs a note in the gem setup guide |
| Hosted checkout | `checkout(mode:, line_items:, success_url:, cancel_url:)`. A line is a price id or inline `price_data`. `sync_checkout_session` pulls the result. | Good, maps onto `CheckoutLine` |
| Payment plus subscription in one order | Stripe Checkout in subscription mode takes recurring and one-time lines together. One-time lines ride the first invoice. | Good, matches `Checkout::Lines` |
| Refund with our idempotency key | `charge.refund!` merges options into the request body, not the request options, so a key cannot be passed that way. | The adapter calls `stripe_client.v1.refunds.create(params, {idempotency_key:})` itself, then lets Pay sync. This is what the contract already says |
| Customer | One `Pay::Customer` per owner and processor. Pay does not reconcile with existing Stripe customers. | The adapter must find or create the buyer's customer, and never match on unverified email |
| Credentials | One global `Stripe.api_key` and one signing secret (a list while rotating). `Pay::Stripe.client_options` can return a key per customer. | Fine for the host platform. Per-platform accounts (D8) will use `client_options` |
| Tax | Stripe Tax is on by default in Pay's examples. Our contract says core works out the tax and the adapter charges it. | Needs a decision, see below |
| Portal | `billing_portal`. | Good |
| Catalog | Products and prices through the Stripe client. | Good, prices archive and replace |
| Retries | Pay sets `max_network_retries` to 2, which adds idempotency keys on retries. | Good |

### Stripe items that need a decision or a check before the gem is built

1. **Tax.** Core computes tax and the adapter must charge exactly that. Stripe's own docs do not say
   how Checkout accepts a merchant-computed tax amount with automatic tax off. The plain option is to
   send tax as its own line (a one-time "Tax" line with the exact cents) and return `tax_cents`
   so core can compare. This should be confirmed in a Stripe test account before relying on it.
2. **Idempotency keys.** Stripe accepts a key up to 255 characters and keeps it at least 24 hours.
   Our keys are derived from the order and payment, which fits. Anything retried after a day needs
   the order state to protect it, which core already does.
3. **Currencies.** Stripe amounts are minor units, but a few currencies are special (for example ISK
   and UGX are sent as two decimals ending in 00). Core's currency table must be checked against
   Stripe's list before enabling those currencies.
4. **Checkout expiry.** A Stripe session can last 30 minutes to 24 hours. `expires_at` must stay in
   that range, and `release_payment` expires the session. The event name fired on expiry needs
   confirming.
5. **Order of events.** Stripe may send events twice or out of order. Event ingestion already dedupes
   by event id. `process_event` must read current state from Stripe (reconcile) and never trust the
   payload alone.
6. **Pay syncs its own tables too.** Pay's handlers update charges and subscriptions on the same
   events. Our `process_event` can run first. It must return `retry` with `prerequisite_missing`
   when Pay has not caught up, which the pipeline already supports.
7. **Stripe gem version.** Pay checks the stripe gem against its own range. The CE dev bundle has
   stripe 19.1.0, while Pay 13 and the current stripe-ruby (21.1.0, API `2026-11-18.endive`) expect
   `stripe ~> 21.0`. The gem declares `stripe ~> 21.0` and `pay >= 13.4`, pins `Stripe.api_version`
   itself, and states the range it was tested with. Pay 13 uses `Stripe::StripeClient` services, so
   tests stub services, and errors are rescued as `Pay::Error`.

## First look at PayPal through Braintree

Pay 13.4.1 has no PayPal processor. It has Braintree, and PayPal is a payment method inside
Braintree. The other route is a PayPal adapter that talks to PayPal directly and does not use Pay
at all. That choice belongs to Rob. It is the first decision in the PayPal track.

Braintree does not fit the contract as it stands. Gaps, most serious first:

1. **No hosted checkout page.** Braintree has no equivalent of Stripe Checkout. A buyer pays through
   a form on our page (Drop-in or Hosted Fields), which produces a payment method nonce that the
   server then charges. The Braintree page says Drop-in is deprecated from 1 October 2026, so the
   client side would use Hosted Fields or the JavaScript SDK. The contract assumes
   `create_checkout_session` returns an https URL. A Braintree adapter needs a second path: a client
   token for the page, then a call with the nonce. This is a contract extension, not an adapter
   detail.
2. **Subscriptions come from plans.** A Braintree subscription is built from a plan defined in
   Braintree, and its billing frequency is the plan's. Our "archive and replace a price" sync does
   not map directly. The adapter would create a plan per recurring price, or only offer lookup of
   plans that already exist.
3. **One-time and recurring cannot share a session.** Core puts both in one order and one checkout.
   With Braintree it becomes a transaction plus a subscription, which the adapter must coordinate so
   a half-paid order is never left behind.
4. **No event id.** Pay hands over a parsed notification and stores only the signature and payload.
   The `kind` is read, and I found no unique event id in Pay's code. `normalize_webhook` would have
   to build a stable id (kind, subject id, timestamp). The SDK should be read to confirm.
5. **Idempotency.** I found no idempotency key for sales or refunds in Braintree's docs. Core must
   record its key before the call and look the transaction up again after a failure, instead of
   sending the same call twice.
6. **Refunds.** Braintree refunds only settled transactions. An unsettled one can only be voided,
   whole. Pay raises an error for a partial refund of an unsettled transaction. The refund result
   needs a "voided" outcome and a rule for partial amounts that wait for settlement.
7. **Webhooks are thin in Pay.** Pay's Braintree handlers cover six subscription events only. Dispute
   and transaction events would be our own handlers. Notifications may arrive out of order, are
   retried after a 30 second timeout, and carry no tolerance guidance, so reconcile on every event.
8. **Currency.** Each currency needs its own merchant account in Braintree. The context would carry
   a merchant account per currency.
9. **Tax.** Tax is sent as an informational amount on the transaction. The charged amount must
   already include it, so core's number is added to the amount and passed along as the tax figure.
   This fits the contract once confirmed.
10. **Marketplace.** Pay marks Braintree marketplaces as unfinished. Nothing here depends on it.

Things that already fit: webhook signature checking is done by Pay, the platform context applies,
and `process_event` as a reconcile step works the same way.

The fuller comparison of direct PayPal and Braintree is in [paypal_braintree_design_note.md](paypal_braintree_design_note.md).

## Contract changes this plan proposes (not built yet)

These come from the gaps above and should be agreed before the Stripe gem starts, so Stripe does not
set a shape PayPal cannot follow.

1. A second checkout path for processors without a hosted page: capability `client_checkout`, with a
   call that returns what the page needs (a client token) and a call that takes the nonce and
   charges. Stripe does not use it.
2. A refund outcome of `voided`, and a way to say "this amount cannot be refunded yet".
3. A statement in the contract that core records its idempotency key before any money call, and that
   an adapter for a processor without keys must look the transaction up before retrying.

## Order of work

1. Now (this change): contract text, conformance suite, readiness message.
2. After MVP 1 is live: Stripe gem stage B0. Skeleton, registration, the suite passing.
3. B1 catalog sync and lookups. B2 checkout and the return path. B3 webhooks and `process_event`.
   B4 refunds. B5 portal. B6 Stripe test-account walk of tax and currencies. B7 release.
4. Decide Braintree through Pay or direct PayPal. Then agree the contract changes above.
5. PayPal gem on the same stages, starting with the checkout path.

Each stage ends with the shared suite green and a short walk on a Stripe test account.

## Decisions settled 2026-11-30

- **Gem name:** `better_together-stripe`, module `BetterTogether::Billing::Stripe`, so a sibling
  `better_together-paypal` fits beside it. Earlier text that says `better_together-billing-stripe`
  means this gem. The repository is created by the maintainer's personal GitHub user, not a bot.
- **v1 scope:** the host platform only, one Stripe account, no Connect. Per-platform keys, merchant
  of record and Connect come later and need platform-scoped uniqueness indexes first.
- **Core prerequisites, each a small PR on `feature/billing`:** refunds called through the adapter,
  the buyer portal, a processor-neutral checkout return parameter (`checkout_session`), paying again
  after a session lapses, and the `voided` refund outcome. `client_checkout` waits for PayPal.
- **Port from PR #1581:** ideas only (the event payload sanitizer, checkout and subscription re-fetch
  with an ownership check, the merchant account from `event.account`, Stripe CLI dev tooling with the
  key from the environment). Models, migrations, controllers and screens are not ported.
