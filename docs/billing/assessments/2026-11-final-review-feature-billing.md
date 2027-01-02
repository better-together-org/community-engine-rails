# Final review of feature/billing before merge to main

Reviewed 2026-11-28 at `be5ac5c76` (head of `feature/billing`, after PRs #2386 to #2393 and #2395). Scope is MVP 1
from [mvp_definition.md](../mvp_definition.md): the host platform sells plans and products to its own people, with
offline payment methods. Stripe, PayPal and hosted-platform selling are out of scope and stay off.

## Automated gates, run on the head

| Gate | Result |
| --- | --- |
| Rubocop, all 4154 files | No offenses |
| Brakeman (`-w2`) | 0 warnings, 0 errors. Two obsolete ignore entries remain in the ignore file and can be removed |
| Bundler-audit | No vulnerabilities (advisory database of 2026-11-22) |
| i18n (missing keys, interpolations) | Clean for en, es, fr, uk |
| Diagram check | Current, nothing to regenerate |
| GitHub checks on the head | CodeQL, Brakeman, i18n-health, render-and-verify and 6 others passed. The full spec run, `prepare` and `subsystems` were still running when checked. Do not merge to main until they are green |

Not run locally: the full spec suite (CI is the authority) and the browser specs on a second machine.

## Migrations

35 migrations are new against main; 26 are billing. Every one that creates or adds a table, column or index
checks first (`table_exists?`, `column_exists?`, index or constraint checks), so an interrupted host-app upgrade can
be run again. The conversion of one-time plans into products is an empty step by design (nothing was sold with the old
plans table), and its down step refuses. Nothing destructive touches data that exists in production today, because
billing has not been live anywhere.

## Code left behind

No debugger calls, `TODO` or `FIXME` in the billing app code (the only matches in `lib` are generator templates for
other features).

## MVP 1 exit criteria

| Area | State | Evidence |
| --- | --- | --- |
| Plans, free plan, storage and feature grants | Met | Plan, entitlement and free-plan specs; free plan checks out to a paid $0 order |
| Storefront, comparison, refund policy shown before buying | Met | `billing_catalog_compare_spec`, `catalog_storefront_spec`, catalog screenshots, axe scans |
| Checkout: extras, several prices, agreements, tax lines, offline methods, receipts | Met | Checkout, mixed-order, tax and offline-payment specs; `billing_buyer_journey_spec` |
| Buyer account: orders, subscriptions, credit, cancel, resume, plan and interval change, renewal method, refund request | Met | `billing_buyer_account_spec` and request specs |
| Steward back office: refunds, walk-up sales, tax and revenue reports | Met | Refund, walk-up and report specs |
| Safety: earlier findings fixed, billing off is inert, only the host sells | Met | #2145 to #2166, platform isolation specs, the stack 2.1 locks and indexes pass |
| Operability: why billing is off, what to set up | Met | Readiness checklist (queue worker, agreements, method, and now installed processor); clear page when off |
| Docs: screenshots, diagrams, four locales, DOM contracts | Met for the build, one open item | es, fr and uk wording is unreviewed by a person |

## Still open, none blocks a merge to main with billing off

1. **A person's pass on a configured instance** and on a public platform. Specs cover the journeys, but nobody
   has clicked through a deployed one yet.
2. **Translation review** of es, fr and uk billing text by a native speaker.
3. **Legal review** of the purchase and refund agreement texts. Hosted-platform gates stay off until done. Host-only
   selling does not need the hosted ones but does need the host's own purchase terms read by someone qualified.
4. **Access contract deviation BL-1**: managers and stewards read buyers' financial records without a separate audited
   grant. Decision 2026-11-28: accepted for MVP 1 while the host is the only seller. It must be closed (audited grant, or
   split of what stewards see) before any other platform sells through billing.
5. **Deferred and not built**: members-only message (issue #2392), buyer tax id (after MVP 1, never changes tax),
   cross-order receipts.
6. **#2394** (processor contract plan, shared suite, installed-processor check) was still running CI.
7. Two obsolete Brakeman ignore entries to delete.

## Risks to watch after release

- Billing queue: a paid order starts its subscription through a background job. The readiness check flags a missing
  or backed-up worker; confirm it is running before enabling.
- Stale containers after a deploy: follow the stale `upcoming` container check in the deployment skill.
- First real payment is an offline one. Test with a zero-priced plan, then a small real cash or e-transfer sale.

## Recommendation

Safe to merge `feature/billing` to main with billing switched off, once the full CI run on the head is green and the
host's purchase terms are reviewed. Switch it on for the host platform only after a person's pass on staging and the
worker check, with offline methods first.
