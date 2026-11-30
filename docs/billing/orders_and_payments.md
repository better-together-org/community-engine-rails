# Orders and payments

An **order** is what a person is buying, from the platform or one of its sellers, and where it stands. It is processor-neutral: it has **line items** (what is bought), **payments** (how it is being paid, possibly in parts by different methods) and, if money goes back, **refunds**. The same records serve a vendor processor, cash, a cheque, an e-transfer and later store credit, event tickets and paid exchanges, so none of those needs its own bookkeeping.

Sales, revenue, tax collected, refunds and payment methods are reported on the metrics dashboard: see [Billing Tax Reports](tax_reports.md).

## Records

| Record | What it is | Notes |
|---|---|---|
| `Billing::Order` | The purchase | Platform-bound; an optional `seller` (community or person; empty means the platform); the `buyer` (a person); an optional `on_behalf_of` (a community or person the purchase is for); a `purpose`; a `number` such as `BT-7Q2K9XMA`, unique per platform; totals; `placed_at`, `expires_at`, `paid_at`, `cancelled_at`; an optional `subject` (what it is about) |
| `Billing::LineItem` | One thing on the order | A polymorphic `purchasable` limited to models that opt in with `Billing::Purchasable`. It **copies** the description and price when the order is placed, so changing a plan later never changes an order that exists |
| `Billing::Payment` | One payment against an order, through one method | `processor` is the method (a vendor, `cash`...); an **idempotency key** unique per platform makes a repeated request find the payment it already made |
| `Billing::Refund` | Money given back against one payment | A vendor refund is made at the vendor and recorded `succeeded` when the processor reports it; for cash, a cheque or an e-transfer the seller says they handed it back (`recorded`). Cannot exceed what is left to refund |

Every table carries `platform_id NOT NULL`, and each child is tied to its parent's platform by a **composite foreign key** `(parent_id, platform_id)`, so a line, payment or refund can never belong to a different platform than its order, even if code tried. A child takes its platform from its parent, never from the request. Money is whole minor units plus an ISO currency; there is no default currency.

![Order lifecycle](../diagrams/exports/png/billing_order_lifecycle_flow.png)

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> awaiting_payment : placed
  draft --> cancelled
  awaiting_payment --> partially_paid : a part is paid
  awaiting_payment --> paid : paid in full
  awaiting_payment --> cancelled : nothing paid
  awaiting_payment --> expired : hold ran out
  partially_paid --> paid
  partially_paid --> expired
  expired --> paid : late payment
  expired --> partially_paid
  expired --> cancelled
  paid --> partially_refunded
  paid --> refunded
  partially_refunded --> partially_refunded
  partially_refunded --> refunded
  cancelled --> [*]
  refunded --> [*]
```

**Diagram Files:**
- [Mermaid source](../diagrams/source/billing_order_lifecycle_flow.mmd) - editable source (with the payment states)
- [PNG export](../diagrams/exports/png/billing_order_lifecycle_flow.png) - high-resolution image
- [SVG export](../diagrams/exports/svg/billing_order_lifecycle_flow.svg) - vector graphics

## Status moves along set paths

An order's status can only follow the paths above (`Order::TRANSITIONS`), enforced in the model, so a paid order cannot quietly become a draft again and a cancelled order is final. (A refunded order is not: a refund can fail after it was recorded, which puts the order back to paid or part refunded.) A **late payment can still pay an expired order**: a cheque that arrives after the hold ran out is not lost. A payment likewise follows `pending` to `succeeded`, `failed` or `cancelled`, then to `partially_refunded` or `refunded`; a failed payment can be tried again.

## Services

All in `app/services/better_together/billing/`. Each is safe to call twice.

- **`Orders::Place`** creates the order and its line items in one transaction, holds what is sold (`Purchasable#reserve!`), and leaves it awaiting payment for 72 hours unless told otherwise. It refuses an order with no line items, something that cannot be bought or is not for sale, something that belongs to another platform or is sold by someone else, and line items in different currencies. If anything refuses part-way, nothing is left behind and nothing stays held. An order that costs nothing is settled at once.
- **`Orders::AddPayment`** adds one payment part (by credit, a manual method or a processor) to an order, from checkout, the order page or a renewal; see [partial_payments.md](partial_payments.md).
- **`Orders::Settle`** works out where an order stands from its payments and refunds (net money) and moves it there, under a row lock, so two payments arriving together settle it one after the other.
- **`Orders::Cancel`** cancels an order with no money against it (net of refunds), cancels what was waiting, and gives back what it held. A part-paid order is cancelled once each part has been returned (`Orders::ReturnPayments`; see [partial_payments.md](partial_payments.md)).
- **`Orders::Expire`** lets an unpaid order whose hold ran out lapse (re-checked under the lock, so one paid meanwhile is left alone). An order with money against it never lapses: its unpaid parts end and it stays open (see [partial_payments.md](partial_payments.md)). `ExpireOrdersJob` runs it hourly on the `billing` queue, one order at a time, so one bad row never stops the sweep. It is a maintenance sweep, like the event sweeps, and the only cross-tenant read here.
- **`Payments::Create` / `Succeed` / `Fail` / `Cancel`** start, confirm, fail and let go of a payment. `Create` refuses more than is owed, counting other payments in flight (`pending` and `processing`), so parts cannot add up to more than the total. `Cancel` also tells the processor (after the change is saved; an unreachable processor is logged and does not stop the order being let go).
- **`Refunds::Record`** records money given back, moves the payment to partly or fully refunded, and settles the order. A refund is recorded **once** whether core asked for it or the processor reported it: it is found by its idempotency key, then by its `processor_reference`. **`Refunds::Resolve`** finishes a `pending` refund as `succeeded` or `failed`; a failed one stops counting, the payment and order go back, and the operators are told.

## Paying through a processor

`Orders::Place` with a processor method (one the platform has configured and that takes a checkout) opens a **pending payment** for the balance, with the key `checkout:<order>:1`. The buyer's order page then shows **Pay now**, which goes to `POST /billing/orders/:id/pay` (a button, so a link or crawler cannot start a checkout; signed in, the order must be theirs, throttled per IP):

1. `Checkout::Start` asks the adapter for a `CheckoutSession` (url, reference, expires_at) for that payment, given the tax core worked out (`tax_cents` added, `included_tax_cents`, `prices_include_tax`; the session may report the `tax_cents` it will charge), with the order, payment and platform ids as metadata, and keeps the session reference on the payment. A payment that needs the buyer to act (`failure_code: action_required`, for example a bank confirmation) is sent to the processor's own page for that instead. Only an **https** address is ever redirected to.
2. The processor brings the buyer back to `GET /billing/orders/:id/checkout_return`. The session id in the address is believed only if it is the one we sent this buyer to for this order (Pay's own `Pay.sync` accepts any id). The adapter syncs the processor's state, which is optimistic; **the webhook decides** whether the payment succeeded.
3. Pay's own payment page stays closed (it is not signed in and calls the processor with a caller-supplied id). This route replaces it as the way back to a payment that needs the buyer.

Because the processor, not our hold, is the authority on whether money arrived, `Payments::Succeed` with a processor `reference` also succeeds a payment we had given up on: a card retried in the same session, or a session that outlived the hold. A late payment pays an expired order. **Money for an order that was cancelled** is recorded (it did arrive), the order stays cancelled, a refund is recorded as `pending` for the processor to make, and the operators are told (`payment_orphaned`). A charge whose `amount_cents` differs from the amount core asked for (the order's total with its tax) is recorded as charged and flagged to the operators once (`payment_amount_mismatch`) for review, never absorbed silently. A payment the processor has **in flight** (`processing`, a bank debit) stops the order expiring. The charge Pay recorded is linked as `payment.pay_charge` (same platform, one payment per charge), and `processor_reference` is the processor's charge id, which equals `Pay::Charge#processor_id`.

For a **trialing or active** Pay subscription an order that began it needs no payment: `Orders::Settle` marks it paid. Stripe renewals are not mirrored into orders: they stay the processor's invoices and `Pay::Charge` rows.

## Checkout steps and the progress bar

Checkout is one GET-driven page (`billing/checkouts/new`) that shows one step at a time, moving on as the buyer's choices arrive in the query string (`step=address` goes back to the address), then the order page for paying. Each later step has a link back to the one before it, and the browser's back button follows the steps. The order is **Review, Billing address, Payment method, Agreements, Pay, Done**. The address comes before the payment method because tax is worked out from where the buyer is billed, so the total is known when they choose how to pay. A free order has only Review and Agreements.

Nothing is saved before the order is placed: the chosen address travels in hidden fields, and a new address is stored only when `Orders::Place` runs. If the order is refused at that point (a changed total, or an address the buyer is not allowed to use), the buyer returns to the step that needs fixing.

The bar is `billing_checkout_progress(current:, free:, offline:)` (`BillingCheckoutProgressHelper`), a thin layer over the generic `step_progress` helper (`StepProgressHelper`), which any multi-step flow can reuse. `billing_checkout_steps` is the one place the order is defined. On the order page the bar shows Pay while the order is open and Done once it is paid; it is hidden for cancelled and expired orders. Which payment methods a given buyer may use is a separate rule set, not part of this change.

![Progress bar on the payment method step](../screenshots/desktop/billing_checkout_progress_method.png)
![Progress bar on a phone, order awaiting payment](../screenshots/mobile/billing_checkout_progress_pay.png)

## What can be bought

A model opts in with `Billing::Purchasable` and describes itself: `purchasable_description`, `purchasable_amount_cents`, `purchasable_currency`, and `purchasable?` (can it be bought now). It may also hold something back while an order waits: `reserve!(quantity:)` when the order is placed and `release!(quantity:)` when it is cancelled or expires. A plan holds nothing. A ticket type will hold a place. The registry means a line item never resolves a type from a string.

It also answers five questions the order engine asks instead of testing for a class. Each default is the plain one-off answer, so a new kind of purchasable overrides only what differs; an implementation that inherits the defaults is never started as a subscription and never fulfilled through its own order, so a kind that needs either must override the matching hook.

| Hook | Default | Meaning | Used by |
|---|---|---|---|
| `renews?` | false | Buying it starts a recurring subscription | `Checkout::Methods` (the order's purpose), `Subscriptions::Start` |
| `extra?` | false | It is an extra sold with something else, never on its own as the main purchase | `Checkout::Methods`, `Subscriptions::Start` |
| `plan_line?` | false | It counts as a plan line when an order is checked for a single plan | `Subscriptions::Start` |
| `fulfilled_by_order?` | false | Paying the order is what gives the buyer what it includes, through `SyncOrderEntitlementJob` | `Orders::Settle` follow-up |
| `held_by?(person)` | false | The person holds it now (a live entitlement, a subscription, or a paid order that stands) | dependent purchases (PS-4) |

A plan answers: `renews?` and `plan_line?` always, and is never an extra or fulfilled through its own order. A price answers `fulfilled_by_order?` through its product, and `extra?` when its product has purchase requirements.

## Who sees what

| Page | Who | Reached through |
|---|---|---|
| `/:locale/billing/orders` | A buyer, for their own orders | `billing_owner.billing_orders.bought_by(person)` |
| `/:locale/billing/sales` | A steward of the platform, for what the platform itself sells | `billing_owner.billing_orders.sold_by_platform` |

Another buyer's order, another platform's order, and an order a community or person sold are all a 404 on these pages. Both pages answer 404 while billing is off for the platform, and a visitor is sent to sign in. The pages are read-only: orders are created by the services above, and the checkout and the pay screens arrive with the purchase agreements and the offline payment methods ([purchase_agreements.md](purchase_agreements.md), [offline_payment_methods.md](offline_payment_methods.md)).

## Data

See the order tables in [billing_schema_erd.mmd](../diagrams/source/billing_schema_erd.mmd). Guarantees held by the database: `platform_id NOT NULL` with a foreign key on all four tables; the composite keys above, backed by unique `(id, platform_id)` indexes; `(platform_id, number)` unique; `(platform_id, idempotency_key)` unique for payments and for refunds.

## Order language

`placed_locale` is the language the order was placed in and `document_locale` is the language chosen for its documents (empty until chosen). See [PDF documents](pdf_documents.md#language).
