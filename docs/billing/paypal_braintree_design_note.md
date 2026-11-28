# Design note: PayPal, direct or through Braintree

Status: assessment, not a decision. Stripe is the first processor. PayPal is next. This note
compares the two ways to get there so the choice can be made before the PayPal gem starts.
It reads against the contract in [processor-adapters.md](processor-adapters.md) and the Stripe
plan in [processor_contract_plan.md](processor_contract_plan.md).

Facts below come from PayPal and Braintree developer pages read on 2026-11-28. Where a page did not
say, this note says "not found". Each of those is a check for a sandbox account, not an assumption.

## The two routes

- **Braintree through Pay.** Braintree is a payment gateway owned by PayPal. It takes cards, and PayPal
  is one of its payment methods. Pay 13.4.1 has a Braintree processor (customers, charges,
  subscriptions, six subscription webhooks). Pay has no PayPal processor.
- **Direct PayPal.** An adapter that calls PayPal's REST APIs (Orders v2, Subscriptions v1, Payments,
  Vault v3). It sits outside Pay: our own webhook endpoint, our own signature check, our own
  customer records. PayPal's developer pages list no Ruby SDK, so it would be plain REST over OAuth2
  client credentials.

## Fit against the contract

| Contract need | Direct PayPal | Braintree through Pay |
| --- | --- | --- |
| Hosted checkout that returns an https URL | Likely. Orders v2 has an approval step for the buyer. The create-order response was not fully read, so the approval link is **not confirmed** | No. The buyer pays in a form on our page, which makes a payment token we then charge. Drop-in is deprecated from 1 October 2026 |
| One-time and recurring in one order | Not confirmed. Plans have a plan-level setup fee. A one-time item plus a plan in one approval was **not found** | No. A transaction plus a subscription, coordinated by the adapter |
| Catalog sync (archive and replace) | Products and plans can be created by API. A subscription can override plan values inline | Plans are defined in Braintree and set the billing frequency. Our sync does not map directly |
| Tax computed by core | Good. The caller sends `tax_total` and the total must equal the breakdown. PayPal does not compute it | Tax is an informational amount. The charged amount must already include it |
| Idempotency | `PayPal-Request-Id` on create order, refund, create subscription, create plan, capture. Kept 45 days for refunds and 72 hours for subscriptions and plans. Not every endpoint takes it | **Not found** for sale or refund. Core must record its key first and look the transaction up before a retry |
| Refunds | Capture refund, full or partial. The refund window was **not found** | Settled transactions refund. Unsettled ones can only be voided, whole |
| Webhook signature | Verify with the transmission headers, or call the verify endpoint | Pay verifies it |
| Webhook event id | Events carry an `id`. Uniqueness is not stated, so ingestion keys on it and the suite requires it stable | None found. The adapter builds one from kind, subject and timestamp |
| Webhook delivery | Retried up to 25 times over 3 days. Ordering not stated | Retried after a 30 second timeout. May arrive out of order |
| Returning buyers | Vault v3 tokens. A PayPal wallet needs a billing agreement the buyer completes. Needs vaulting enabled on the account and risk data (FraudNet or Magnes) | Customer and vaulted payment method through Pay |
| Currency | CAD supported. HUF, JPY and TWD have no decimals | A merchant account per currency |
| Canada | No Canada-specific limit found. Card subscriptions are stated for US and AU merchants only | Braintree availability for a Canadian merchant account was not checked |
| Runs through Pay | No. Pay's webhook tables and subscription sync do not apply | Yes, partly. Pay's Braintree support is thin |

## What each route costs us

**Direct PayPal**
- Closest to the contract as it stands: a redirect, then a return, then a capture.
- More of our own code: webhook endpoint and verification, a customer record, subscription sync
  that Pay would otherwise do. Core already owns the event pipeline, so the webhook endpoint is
  the only new surface. It must join the same dedupe and retry path as Pay's events.
- PayPal wallet and PayPal's own card option only. No second card processor.

**Braintree through Pay**
- Cards and PayPal under one merchant account, and a second card processor beside Stripe.
- Needs the contract extension agreed for Stripe (a second checkout path for a processor with no
  hosted page), and more: plans as catalog items, order coordination across a transaction and a
  subscription, and a thin webhook set.
- Gaps that stay open until the SDK is read: the event id, and idempotency.

## Recommendation

Take direct PayPal as the PayPal track, if the aim is "let people pay with PayPal." It fits the
hosted-checkout contract with the least extension, and it does not drag Braintree's gaps into the
core. Choose Braintree only if a second card processor is also wanted. That is a business
decision, not an engineering one.

Either way the contract changes already agreed for Stripe cover the shared needs (second checkout
path, a voided refund outcome, idempotency key recorded before any money call). Direct PayPal
needs one more: a way for an adapter to own its webhook endpoint when the processor is not in Pay.

## Checks before the PayPal gem starts

1. Create an order in a sandbox and confirm the approval link, and what `experience_context` the
   return and cancel URLs need.
2. Test a one-time item and a plan in one buyer approval. If it is not possible, the order is
   split like Braintree's.
3. Confirm the refund window and partial refund rules on a capture.
4. Confirm event ids are unique and what order events arrive in.
5. Confirm subscription support for a Canadian merchant, and which payment sources it takes.
6. Confirm vaulting for a PayPal wallet, and the risk data it asks for.
7. Read the Braintree SDK for the notification id and any idempotency option, only if that route
   is chosen.

## Decision for Rob

Direct PayPal, Braintree through Pay, or both in that order. Nothing in core needs to change for
this choice; it only decides which gem is written second.
