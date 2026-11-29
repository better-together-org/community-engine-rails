# Billing currencies

A platform's stewards choose which currencies it sells and gives store credit in, and which one is the default.

## Where it lives

- Screen: `/billing/currencies/edit`, linked from the payment methods page (`#billing-currencies-summary`). A multi-select (SlimSelect) lists the currencies in use; a select sets the default, and only offers what is picked.
- Storage: the platform's `settings` (`billing_currency_settings`: `enabled` list and `primary`). No table or migration.
- Rules: `Billing::Currencies::Update`. The default must be among the currencies in use, codes must be billable, and a currency cannot be dropped while a price on sale, a live subscription, an order waiting for payment or unspent credit uses it. The screen says which.

## What it controls

- Until a steward chooses, nothing changes: the currencies in use are the host's `BT_BILLING_DEFAULT_CURRENCY` plus the currencies of prices on sale, and new prices are not refused for their currency.
- Once chosen, a new price (plan or product), a promotion and a store credit grant must be in one of them. The price, plan and credit forms offer only those, starting with the default.
- `Credit::Grant` enforces it for steward grants (a promotion's currency is checked when it is made). Refunds and adjustments hand back money already paid, so they are never refused for currency.
- The plan form's currency lookup is limited to the chosen currencies.
- Existing prices keep their currency. Default when nothing is chosen: `Configuration.primary_currency`.

Screenshots: `docs/screenshots/{desktop,mobile}/billing_currencies_*.png`.
