# Household seats and fixed-date terms: design and implementation plan

Status: decisions recorded 2026-11-30 against `feature/billing` at `5033233f1`. Docs only. Nothing in this change touches code, views, models, policies or the coverage matrix.

This plan covers the two features the [browser coverage matrix](browser_coverage_matrix.md) lists as planned only: row F8, household or seat memberships (one membership that covers several people), and row F9, fixed-date terms (a term that ends on a set calendar date, such as a season, instead of running a set length). The matrix names both as "Stage 4 item 1a". No document in the repo defines Stage 4 or item 1a, so this plan takes its scope from the two matrix rows and the decisions in section 2.

The plan is written so a later session can build it phase by phase. Section 2 records the decisions the design rests on, and what is out of scope. Sections 4 and 5 say who is involved and what they must be able to do. Section 6 is the design, section 7 the access contracts, section 8 the build in reviewable phases, and section 9 the matrix rows that replace the two TODO rows.

## 1. Summary

**Household and seat memberships.** A person buys one subscription that covers more than themselves. Two shapes are supported by one mechanism, built in this order. A household plan has a flat price and covers up to a set number of people (for example a family membership for up to four); it comes first. A per-seat plan charges a price for each seat and the buyer picks how many (for example five seats for a small team of individuals); it follows in a later phase on the same mechanism. The buyer, called the household manager in screens, invites people by email, and each person who accepts gets exactly what the plan includes: the same community role, feature access and quota allowances a solo subscriber gets. The buyer stays the payer. Seat holders never see what the buyer paid or how.

**Fixed-date terms.** A price can say that its term ends on a calendar date instead of after a number of months. A season that ends on August 31 is the example. A fixed-date price either runs once (a season pass that never renews) or repeats every year on the same month and day (a yearly membership that always ends on August 31). Someone who joins part way through the term pays a share of the price worked out by days, or the full price when the steward chose that. The date is read in the platform's time zone and means the end of that day.

**One mechanism, not two new subscription systems.** This follows the standing decision that subscriptions are one generalized mechanism and never feature-specific. The existing subscription term, its periods, the entitlement that follows payment, the grants that give roles and quotas, the renewal and grace jobs, plan change with proration and the notification catalog are reused. The plan adds two small things to them: a rule for where a period ends (fixed date or length), and a way for one entitlement to be shared out to several people (seat assignments). Nothing new decides when access starts or stops: it still follows what is paid.

**Privacy.** The household member list and invitees' email addresses are personal data. Only the buyer sees them. Stewards and platform operators see counts and statuses and nothing else. Reading the list for support is a separate audited break-glass grant that does not exist yet, so the contract records it as pending.

**Build order.** Fixed dates first, because they touch the period maths that seats rely on, then seats, in seven small stacked phases, each stopping for review. Both ship behind feature gates, off by default.

## 2. Decisions (decided 2026-11-30)

Seven decisions, approved by the maintainer on 2026-11-30. The rest of this plan follows from them.

1. **Seat shapes: a flat household plan first, per-seat quantity in a later phase, one mechanism.** The seat count lives in Pay's own `quantity` column, so per-seat adds no second subscription record and the later phase is small.
2. **The buyer taking a seat is optional and ticked by default.** A buyer who pays for others, such as a parent covering adult children, can untick it, and any buyer can release their own seat later.
3. **People are added by email invitation only, never a directory search.** A buyer must not be able to learn who has an account. An invitation is valid for 14 days and can be resent or withdrawn. A person holds at most one seat per plan, and a person who already has their own subscription to the same plan may still claim a seat (their existing membership is adopted, never removed).
4. **Fixed-date defaults.** A fixed-date price is either a one-time season (never renews, ends on its date) or repeats yearly on the same month and day. A buyer who joins mid-term pays a share worked out by days (the steward may choose full price instead). Access begins at purchase, even if the season starts later. There is no plan change "now" on a fixed-date term: to move, cancel and buy again. A move from the next period between repeating prices with the same end date is allowed.
5. **An unpaid fixed-date renewal invoice is cancelled at the lapse, and the person buys again.** The term is never restarted. A late payment of a full-season invoice would otherwise buy a short term at the wrong price. (Length-based plans keep today's behaviour, where paying late restarts the subscription.)
6. **Dependants without accounts are out of scope** until the repo defines accounts for minors. Every seat holder has their own account and gives their own consent. A parent invites the child's own address.
7. **First release: plans paid by locally settled methods (cash, cheque, e-Transfer, store credit) and sold to people only, not hosting tiers.** This keeps the first release off the hosted platform provisioning work that is not built yet.

### Hosting decisions of 2026-11-10

Decision 7 was checked against the billing decisions of 2026-11-10, which still apply unchanged:

- A hosted platform must accept the hosted platform billing agreement before it enables any billing, and local methods also need the hosted local billing agreement that absolves the host of liability for local transactions. The new jobs and screens inherit this: they act only where `HostedBilling.permits?(:billing)` is true.
- Each hosted platform connects its own processor, and the host acts as merchant of record only after a merchant onboarding agreement. Nothing in this plan uses either, because the first release settles locally.
- Tier C hosting plans (separate app and database) create a provisioning task for BTS operators, through a task system that does not exist yet. This is why hosting tier plans are excluded.

The design keeps room for organisation and hosting-tier purchasers, so they can be added later without rework: seat and term records are bound to a platform and read the payer through the subscription term's existing buyer reference, never through a person-only column on a new table; the "people only, locally settled, no hosting tier" rule is one guard on the plan (one validation, no schema constraint); and seat settings and term rules sit on the plan and price, which hosting tiers already use.

### Out of scope for this version

Stated once here.

- Dependants and minors without their own account (decision 6).
- Hosting tier plans, and organisation purchasers (decision 7 and the hosting note above).
- Plans paid through a processor. `Subscriptions::Adopt` makes terms with no periods for processor-renewed subscriptions; seats and fixed dates on those are not designed here, and Pay's `quantity` is the natural carrier later.
- Plan change "now" on a fixed-date term (decision 4).
- Handing the payer role to someone else.
- A household name beyond "Household of <manager's display name>".
- Support reading a household list. A future break-glass grant, separate and audited, would allow it; the contract records it as pending.
- A distinct season report for finance.
- A limit on rotating people through a seat. If it appears in practice, a per-period change limit is a small addition to `Seats::Invite`.

## 3. What exists today, and what this builds on

Facts below were read from `feature/billing` at the commit above.

- **A subscription is a Pay subscription plus a term.** `Pay::Subscription` is the subscription. `Billing::SubscriptionTerm` holds the plan, the price it was sold at, the payer's choice of renewal method, the anchor its periods count from and the grace end. Pay's own `quantity` column exists and nothing uses it yet. See [subscriptions and renewals](subscriptions_and_renewals.md).
- **Periods are counted from an anchor** by `Billing::Periods`, using months from the price's interval and count, in the platform's time zone, so a period never drifts. Every period has a row in `billing_subscription_periods` with a unique sequence and the invoice order.
- **Renewal.** `GenerateRenewalsJob` makes the next invoice within the plan's renewal lead days. `AdvanceSubscriptionsJob` moves `active` to `past_due` when a period ends unpaid, then to `unpaid` when the grace (plan `grace_days`) ends. `RemindRenewalsJob` reminds a week and a day ahead. A non-renewing subscription is simply one with an `ends_at` set: `GenerateRenewal` skips it and the advance job turns it `canceled` on its date. This is the path a one-time season reuses.
- **Entitlements.** An entitlement has exactly one source (a Pay subscription or a paid order, enforced by a CHECK) and one beneficiary. `Entitlements::Sync` converges its status from the source, then `Reconcile` applies the plan's grants through handlers (`membership_role`, `feature_access`, `quota_allowance`). A membership the person already held is adopted and never removed (`owned: false`). Memberships are made one record at a time so callbacks run and the permission cache expires, with the "you were added" emails suppressed.
- **Grants live on the product.** A Plan is an STI subclass of `Billing::Product`, so its grants are product grants. A plan may only grant a role with no `manage_*` permission.
- **Prices are immutable.** `Billing::Price` never changes once made; a different amount is a new price and the old one is archived. A recurring price has `interval` and `interval_count`.
- **Plan change** (`Subscriptions::ChangePlan`) can move from the next period or now, prorated by time left in the paid period. A more expensive move is invoiced and applied when paid; a cheaper one is credited as store credit. A downgrade guard refuses a move while usage is above what the new plan allows.
- **Checkout** takes one main price. For recurring prices the quantity is forced to 1 in `CheckoutsController`. Purchase agreements are checked by `Checkout::AgreementGate` for the signer, both in the screen and again in `Orders::Place`. Tax is worked out per order line from the buyer's billing address (`Tax::Calculator`, `Orders::ApplyTax`), including renewals, which reuse the last invoice's address.
- **Invitations.** `BetterTogether::Invitation` is an STI table (`CommunityInvitation`, `EventInvitation`) with a secure token, `valid_until`, `status`, `locale`, `invitee_email`, block-aware validation and an `after_accept!` hook. The token landing (`invitations#show`, `accept`, `decline`) is in the communities contract allowlist.
- **Notifications.** One `Billing::Notifier`; kinds and audiences are listed in `Billing::Notifications::Catalog`, with `Recipients` resolving audiences, `NotificationReceipt` for never-twice.
- **Access contracts.** Billing has `config/access_contracts/billing.yml` with a resource per policy, probes in `spec/support/access_contract/billing_resources.rb`, and one known deviation (BL-1: platform stewards read buyers' financial records, kept until an audited grant exists).
- **No billing API, MCP or federation surface exists.** Nothing under `app/resources` or `app/tools` names billing, so none is added or affected.

## 4. Stakeholders

### 4.1 Household and seat memberships

| Stakeholder | Can | Cannot |
|---|---|---|
| Buyer and primary payer (the household manager) | Buy a household or per-seat plan, choose seat count at checkout (per-seat), take a seat or not, invite people by email, resend or withdraw an invitation, remove a seat holder, release their own seat, raise the seat count now (invoiced, prorated), lower it from the next period, cancel or resume the subscription (which affects every seat), see the list of seats with display names and invited emails | See anyone's other memberships, activity or private content. Pick people from a directory. Hand the payer role to someone else (not in this version). Read other households. |
| Seat holder (active member) | Use everything the plan grants, see that they hold a seat and whose household and plan it is, see when it ends, leave at any time, claim no more than one seat per plan | See what the payer paid, the payer's billing address, other seat holders' emails, or the invitations. Remove anyone else. Change the plan or seat count. |
| Invitee with no account | Open the invitation link, read what accepting means, sign up through the normal sign-up flow (with the platform's usual agreements) and land on the seat claim, or decline | See anything about the household beyond the plan name, the manager's display name and the end date. Claim after the invitation expires or was withdrawn. |
| Invitee who already has an account | Accept or decline while signed in; keep their own separate membership if they have one | Hold two seats of the same plan. Accept someone else's invitation. |
| Steward (platform billing manager, `manage_platform`) | See subscribers with seat capacity, filled and invited counts and statuses, waive, extend grace or cancel a household subscription as for any other (which ends every seat at the end), set the plan's seat settings | See seat holders' names, invitees' emails or who is in which household. Edit or remove individual seats. See seat entitlements beyond what existing subscriber screens show. |
| Platform operator or host (host platform stewards, for a hosted platform) | Nothing about another platform's seats. Hosted platform stewards act as stewards on their own platform | Reach any seat, invitation or household of a hosted platform (tenant isolation, state `other_platform`) |
| Tax or finance reader | Read revenue and tax by rate exactly as today; seat lines are ordinary order lines with a quantity | See membership lists. Tax is on the payer's address, never the seat holders' |
| Support (no standing role) | Nothing by default. A future break-glass grant, separate, audited, expiring and visible to the payer, may read a household's list | Read the list or emails through any standing role. The grant persona is pending in the contract and not built |
| System jobs | Expire invitations, redact ended invitations' emails, converge seat entitlements with the subscription, release seats when the subscription ends, remind of season ends, send notices | Act on a platform whose billing is not permitted (suspended hosted platforms are skipped, as the renewal jobs do) |
| API and MCP consumers | None exist for billing and none are added | Read seats through any API or MCP tool |
| Blocked person | Nothing | Be invited by someone who blocked them or who they blocked (existing block-aware invitation validation) |
| Visitor | See that a plan covers up to N people or is priced per seat, on the public catalog | See any household |

### 4.2 Fixed-date terms

| Stakeholder | Can | Cannot |
|---|---|---|
| Buyer | See the end date and what they pay today (prorated or full) before paying, buy until the sale closes, see "ends on" and "renews on" on their subscription, cancel a repeating term at the end, resume it before the end | Buy a one-time season after its end date. Be charged more than the steward's rule yields. Change plan now on a fixed-date term (this version) |
| Renewing member | Receive a renewal invoice before each season ends, pay it, and keep access through the grace if it is late | Pay an invoice after its season has ended and have it buy a different season (the invoice is cancelled at the lapse; buy again) |
| Steward | Create a fixed-date price on a plan (date, repeat or not, how late joiners are charged, minimum days left), see the end date and renewal status per subscriber, waive, extend grace or cancel as for any term | Change the date of a price once made (prices are immutable; make a new price and archive the old one). Move a subscriber between prices with different end dates |
| Platform operator or host | On a hosted platform, nothing beyond what that platform's own stewards do. Fixed dates are not offered on hosting tier plans (section 2) | Reach another platform's terms |
| Tax or finance reader | Read the revenue of a partial first term as an ordinary order line of a lower amount | See a distinct "season" report (none in this version) |
| Support | As above, nothing standing | |
| System jobs | Generate the renewal for the next season, move a term to past due and unpaid, end a one-time season on its date, remind buyers before a season ends | Run for a suspended hosted platform |
| API and MCP consumers | None exist for billing | |
| Visitor | Read "ends August 31" and the price on the catalog | |

## 5. User stories

The stories use the format of [user stories and coverage](user_stories_and_coverage.md): a numbered story, a coverage mark (all M, missing, today) and here the acceptance criteria in place of "today". Existing scenarios 0 to 5 are unchanged; these are scenarios 6 and 7. In scenario 6, stories 6.4, 6.16, 6.17 and the per-seat parts of 6.1, 6.2, 6.18 and 6.24 are built in the per-seat phase (phase 6); the rest are built with the household plan. Three personas are added to that document's list: P13 household manager (the buyer who pays), P14 seat holder, P15 invitee. P9 is the steward in these stories.

### Scenario 6: household or seat memberships (matrix row F8)

| # | Story | Cov | Acceptance criteria |
|---|---|---|---|
| 6.1 | As P9 I mark a plan as a household plan (flat price, up to N people) or a per-seat plan (price per seat, between a minimum and a maximum). | M | The plan form offers seat mode (none, household, per seat), seats included, and seat maximum. Allowed only for a plan sold to people, paid by methods Community Engine settles itself, and not a hosting tier. The mode and capacity cannot be lowered once a subscription exists, only raised. The catalog card says "covers up to 4 people" or "per person". |
| 6.2 | As P12 I read that a plan covers several people and what that costs. | M | Public catalog and plan detail show the capacity or the per-seat price with its total for the minimum. Sign-in is asked for only at purchase. |
| 6.3 | As P13 I buy a household plan, and take a seat. | M | Checkout shows "Covers up to 4 people" and a ticked "I take a seat". The order has one plan line. After payment the subscription starts, the buyer's seat is active, and the plan's grants apply to the buyer through their seat. |
| 6.4 | As P13 I buy a per-seat plan and choose how many seats. | M | Checkout shows a seat count between the plan's minimum and maximum and the total updates. The recurring line carries that quantity, tax is on the line total, Pay's quantity equals the seats bought, and renewals invoice the same quantity. A count outside the limits is refused on the server. |
| 6.5 | As P13 I buy for others and do not take a seat. | M | Unticking "I take a seat" leaves every seat open. The subscription and its entitlement exist, but nothing is granted to the buyer. A per-seat purchase of N seats is N open seats. |
| 6.6 | As P13 I invite a person by email into an open seat. | M | The invitation form asks for an email only. It is refused when no seat is open (invited seats count as taken), when the address is already invited or holds a seat in this household, when either person has blocked the other, or when the buyer is not the payer. The invitee is emailed in their language. The seat shows "Invited, expires on" with no other detail. |
| 6.7 | As P13 I withdraw or resend an invitation. | M | Withdrawing frees the seat at once and makes the old link useless. Resending issues a new token and a new 14 days. |
| 6.8 | As P15 with no account I follow the link, sign up and land on the seat. | M | The link opens a page naming the plan, the manager's display name and the end date, and says in plain words that the manager sees that they joined or left and nothing else. The normal sign-up flow runs, with the platform's sign-up agreements. After sign-up the seat is claimed and the grants apply. |
| 6.9 | As P15 with an account I accept or decline while signed in. | M | Accepting makes the seat active and queues the entitlement sync. Declining frees the seat and tells the manager. A signed-in person who is not the invitee cannot accept the link. |
| 6.10 | As P15 an expired or withdrawn link tells me so. | M | After 14 days, or after withdrawal, the page says the invitation has ended and suggests asking the manager. Nothing is claimed. The daily job marks it expired, frees the seat and tells the manager once. |
| 6.11 | As P14 I get what the plan includes. | M | The seat holder gets exactly the plan's grants: the same role as a solo subscriber, feature access and quota allowances to their own quotas. "My access" shows the plan, "through the household of <manager name>", the end date and allowance meters. |
| 6.12 | As P14 I already have the same membership through my own subscription. | M | Claiming works. The existing membership is adopted (not removed when the seat ends). My own subscription and the seat both show in "My access". |
| 6.13 | As P14 I already hold a seat of this plan in another household. | M | Claiming is refused with a clear message to leave the other seat first. A person holds at most one seat per plan on a platform. |
| 6.14 | As P14 I leave. | M | A Leave button asks for confirmation. The seat ends at once, only memberships the seat made are removed (silently), adopted ones stay, the manager is told, and the seat is open again. |
| 6.15 | As P13 I remove a seat holder. | M | Removing asks for confirmation, ends the seat at once with the same release rules as leaving, and tells the holder. The manager cannot remove themself this way (they release their own seat instead). |
| 6.16 | As P13 I raise the seat count of a per-seat plan now. | M | The change is invoiced for the extra seats for the time left in the current period (unit price times added seats times the fraction left), taxed like a renewal, and applied when paid. Until paid nothing changes, and the manager can withdraw the request. Refused above the plan's maximum. |
| 6.17 | As P13 I lower the seat count from the next period. | M | Allowed only when the new count is at least the seats filled or invited. The change is recorded and applies when the next period starts; the next invoice is for the lower quantity. Nothing is refunded for the current period. Until then it can be withdrawn. |
| 6.18 | As P13 I move to another plan and the seats follow. | M | A plan change is refused while filled and invited seats exceed the new plan's capacity (the same guard as the quota downgrade guard). When allowed, seat assignments and their entitlements move to the new plan and the grants are reconciled. Proration of a move now multiplies by the seat quantity. |
| 6.19 | As P13 I cancel the subscription. | M | Cancelling ends the subscription at the end of the paid period as today. Every seat keeps access until then. Seat holders get a notice with the end date and a link to buy their own plan. Resuming before the end keeps all seats. |
| 6.20 | As P13 my subscription lapses unpaid. | M | During the grace every seat keeps access, as a solo subscriber does. When the grace ends every seat's entitlement lapses and its owned memberships are removed. Seat records are kept as ended with reason "subscription ended" so paying again can bring them back. |
| 6.21 | As P13 I pay again after a lapse, and the people come back. | M | If the subscription restarts (length-based plan), seats that ended because the subscription ended are reactivated for the same people and their grants reapplied. Seats ended by leaving, removal or expiry stay ended. |
| 6.22 | As P9 I see a household subscription in the subscribers list with seat counts. | M | The subscriber page shows capacity, seats filled, seats invited, with no names or emails. Steward actions (waive, extend grace, cancel, move to current price) work as today and apply to every seat. |
| 6.23 | As P9 I am refused when I try to read who is in a household. | M | No screen or policy lets a steward or manager list a household's members or invitees' emails. The contract row denies it and names break-glass as pending. |
| 6.24 | As P9 I refund an order that paid for seats. | M | A full or partial refund changes no access (as for any subscription today). Reducing seats after a refund is a steward correction on the subscriber page ("set seat count") that applies from the next period and never removes a person who holds a seat. The refund and the correction are logged. |
| 6.25 | As P13 I pay tax on seats. | M | Tax is worked out on the line total (price times seats) for my billing address, never the seat holders' places. The seat-increase invoice and each renewal use my last invoice's address. The order page shows quantity, unit price and tax. |
| 6.26 | As P13 I close my account while I hold a household subscription. | M | The subscription is cancelled at the end of its paid period, seat holders are told with the date, and invitations still open are withdrawn. The person-deletion inventory lists the new tables. |
| 6.27 | As P13 I use the billing hub and subscriptions screens on a phone. | M | Every new screen fits at 320 and 390 pixels with no horizontal scroll, passes the axe scan, and renders in en, es, fr and uk. |

### Scenario 7: fixed-date terms (matrix row F9)

| # | Story | Cov | Acceptance criteria |
|---|---|---|---|
| 7.1 | As P9 I make a price that ends on a fixed date. | M | The price form offers "Term ends": after a length (today's behaviour) or on a date. For a date: the end date, an optional start date (needed to prorate a one-time season), repeat every year (yes or no), how late joiners pay (prorated by days, full price, or start with the next term when repeating), and minimum days left. Allowed only on a plan paid by methods Community Engine settles itself. The price cannot be edited after it is made. |
| 7.2 | As P9 I check the dates before saving. | M | A past end date, an end date before the start, a repeat with a term shorter than 28 days, and "start with the next term" without repeat are refused with a message. A February 29 end date repeats on February 28 in other years and the form says so. |
| 7.3 | As P12 I read when a term ends and what I would pay. | M | The catalog and plan detail show "Ends August 31" or "Renews every August 31", and for a late joiner "from today: $X (share of $Y)" worked out on the server for the platform's date. |
| 7.4 | As P13 I buy a one-time season part way through. | M | The order has the prorated amount (days left over days in the term, rounded to the cent, never below one day's share, never above the price). After payment the subscription runs to the end of the date in the platform's time zone and has an end date (no renewal). |
| 7.5 | As P13 I buy at full price when the steward chose full. | M | The line is the full price and the term still ends on the date. |
| 7.6 | As P13 I try to buy after the end date. | M | A one-time season whose end date has passed is not offered: the catalog shows it as ended, the checkout answers not found, a request that bypasses the page is refused by the server. A repeating price is always for sale. |
| 7.7 | As P13 I try to buy with fewer than the minimum days left. | M | A one-time season is closed for sale. A repeating price with "start with the next term" starts the term now and runs to the end date after the next one, at the full price, and says so before payment. Without that choice it follows the prorated or full rule. |
| 7.8 | As P13 the end date is read in the platform's time zone. | M | A term ending August 31 on a platform in Newfoundland time ends at the start of September 1 there (stored in UTC). A buyer in another zone sees the platform's date and a note naming the zone. Daylight saving changes do not move it. |
| 7.9 | As P13 my one-time season ends. | M | On its date the subscription becomes ended, the entitlement lapses and owned memberships are removed. There is no grace (nothing is owed), and no renewal invoice was made. A notice a week before and a day before says it ends and links to the next season if one is for sale. Content is never deleted. |
| 7.10 | As P13 I see "ends on" and not a cancel button on a one-time season. | M | The subscription page shows "Ends on August 31" and hides cancel and resume. Plan change shows its reason for being unavailable. |
| 7.11 | As P13 my yearly term renews. | M | Within the plan's renewal lead days of the end date an invoice for the next term is made at the full price, taxed like any renewal, and the payer is reminded a week and a day before. Paying early or in time moves the subscription on and its next period runs to the following August 31. |
| 7.12 | As P13 I choose not to renew a repeating term. | M | Cancel at period end is offered as today. The term ends on its date, the open invoice is cancelled, and no renewal is made. Resume before the date restores renewal. |
| 7.13 | As P13 the end date falls inside my grace days. | M | A repeating term whose renewal is unpaid at the end date goes past due and keeps access for the plan's grace days after the date, as any renewal does. When the next term's invoice is paid inside the grace, the new term runs from the old end date to the following fixed date. A one-time season has no grace. |
| 7.14 | As P13 I pay the renewal after the grace ended. | M | The subscription is unpaid and the open invoice has been cancelled at the lapse. I buy again from the catalog and the partial-term rule applies. |
| 7.15 | As P13 I move from one repeating price to another with the same end date. | M | A plan change from the next period is allowed between repeating prices with the same month and day. A move now (prorated) is not offered on fixed-date terms, and a move to a price with a different date or a length-based price is refused, with a stated reason. |
| 7.16 | As P9 I see the end date and renewal status in the subscribers list. | M | The subscribers list and detail show "ends on" or "renews on", and filters keep working. |
| 7.17 | As P9 I refund a partial-term order. | M | The refund works as for any order, pro-rated tax included. Access does not change on refund. |
| 7.18 | As P13 a fixed-date plan also covers several people. | M | A household or per-seat plan may use a fixed-date price. A seat added mid-term is invoiced for the fraction of the term left; seats end with the term; invitations cannot be accepted after the end date. |

## 6. Design

### 6.1 Principle: extend the subscription term, add no parallel system

- A fixed-date term is a subscription term whose period boundaries come from a rule on the price. `Billing::Periods` learns the rule. Nothing else decides when a period starts or ends.
- A one-time season is a subscription with `ends_at` set to the end date at the start, exactly the state a payer's "cancel at period end" produces. `GenerateRenewal`, `Advance` and `Entitlements::State` already treat that correctly, so it gets reminders, a subscription page, grace behaviour and plan data for free.
- A household is one subscription term with seat assignments. Each seat holder gets an entitlement of their own, derived from the same subscription, so the existing handlers, ownership rules, permission cache expiry and quota syncing apply unchanged.
- The same `Billing::TermEnd` rule object is used by `Periods` and (later, if wanted) by the product lifetime `fixed_term`, so there is one idea of "ends on a date".

### 6.2 Data model

**Price (fixed dates)** gains five columns, all part of the immutable terms (`terms_unchanged` checks them):

- `term_end_kind` text, `length` (default) or `fixed_date`.
- `term_ends_on` date, set only for a fixed date.
- `term_starts_on` date, optional, the start of a one-time season, used only to prorate.
- `term_repeats` boolean, default false. When true the term ends on the same month and day every year.
- `short_first_term` text, `prorated` (default), `full` or `next_term` (only with repeat).
- `min_days_left` integer, default 1.

A fixed-date price stores `kind: recurring`, `interval: year`, `interval_count: 1` as its nominal schedule, so every place that compares schedules (plan change, catalog labels) keeps working. Catalog text reads the fixed-date fields first. Validations: fixed date needs a processor-free plan (accepted payment methods only); the end date is in the future when made; repeat needs a term of at least 28 days; `next_term` needs repeat.

**Plan (seat settings)** gains three columns on the products table (Plan is an STI subclass): `seat_mode` (`none` default, `household`, `per_seat`), `seats_included` (household capacity, or the per-seat minimum), `seats_max` (per-seat maximum; equal to `seats_included` for household). A plan with a seat mode must be sold to people only, accept only locally settled methods, and have no hosting tier metadata. This is one guard in one place (decision 7), so allowing other purchasers later means changing that guard, not the tables. Mode cannot change, and seats cannot be lowered, while any term exists.

**Subscription term** gains `pending_seat_count` (integer, null) and `pending_seat_order_id` (the invoice of a raise now), mirroring `pending_plan` and `pending_plan_order`. The seat count itself is Pay's `quantity` for a per-seat plan; for a household plan the capacity is the plan's `seats_included`.

**Seat assignment** (`billing_seat_assignments`, new, created with `create_bt_table`): `platform_id`, `subscription_term_id` (composite key with the platform, like the other billing tables), `person_id` (null while invited, set on claim), `status` (`invited`, `active`, `ended`), `ended_reason` (`left`, `removed`, `declined`, `expired`, `withdrawn`, `subscription_ended`, `seat_count_lowered`), `invited_by_id`, `joined_at`, `ended_at`. Indexes: unique active or invited assignment per term and person; unique active assignment per platform, person and plan (the plan is read through the term, enforced in the service inside the term lock and by a partial unique index on a denormalized `plan_id` kept in step by plan change); partial index on invited seats by term for the expiry job. The person key is `on_delete: :nullify`, and the person deletion inventory lists the table.

**Seat invitation** (`Billing::SeatInvitation < BetterTogether::Invitation`, same polymorphic `invitations` table, no new table): `invitable` is the seat assignment, `inviter` the payer, `invitee_email` as typed, `valid_until` 14 days from sending, `locale` the invitee's choice or the payer's. It reuses token generation, status, block-aware validation, `after_accept!` (which calls `Seats::Claim`) and `decline!`. The email column is personal data: a daily job redacts it 30 days after the invitation ended.

**Entitlement** gains `seat_assignment_id` (nullable, unique, composite key with the platform). The CHECK that says exactly one source becomes: exactly one of Pay subscription, order or seat assignment. The seat entitlement's `product_id` is the plan, its beneficiary the seat holder, and its status and dates are copied from the term's entitlement by `Seats::Converge`. A partial unique index keeps one live seat entitlement per person and plan. The existing "one live entitlement per beneficiary and plan" index only covers subscription-sourced rows, so a person's own subscription and a seat can coexist, as story 6.12 needs. `ChangePlan.switch` already moves the term's entitlements to the new plan; it moves seat entitlements and assignments in the same step.

**The term's own entitlement for a seat plan** exists to hold the shared status and dates, and applies no grants to the payer directly. Grants reach the payer only through their own seat. `Reconcile` skips direct application when the plan's `seat_mode` is not `none`.

```mermaid
classDiagram
  PaySubscription "1" --> "0..1" SubscriptionTerm
  SubscriptionTerm "*" --> "1" Plan
  SubscriptionTerm "*" --> "1" Price
  SubscriptionTerm "1" --> "*" SubscriptionPeriod
  SubscriptionTerm "1" --> "*" SeatAssignment
  SeatAssignment "0..1" --> "0..1" Person
  SeatAssignment "1" --> "0..1" SeatInvitation
  SeatAssignment "1" --> "0..1" Entitlement : seat source
  PaySubscription "1" --> "0..1" Entitlement : term source
  Entitlement "1" --> "*" EntitlementGrant
  Price : term_end_kind
  Price : term_ends_on
  Price : term_repeats
  Plan : seat_mode
  Plan : seats_included
  Plan : seats_max
```

**Seat lifecycle** (per assignment):

```mermaid
stateDiagram-v2
  [*] --> invited : manager invites
  invited --> active : invitee claims
  invited --> ended : declined, expired, withdrawn
  active --> ended : left, removed, subscription ended, count lowered
  ended --> active : subscription restarts, same person
```

**Fixed-date term** (one subscription):

```mermaid
flowchart TD
  B[Buyer picks a fixed-date price] --> Q[Server works out first-term amount]
  Q --> P[Order paid]
  P --> S[Start: anchor, period 0 ends on the date]
  S --> R{Repeats yearly?}
  R -->|No| E[Pay ends_at = the date, no renewal, no grace]
  R -->|Yes| G[GenerateRenewal within lead days: invoice at full price]
  G --> D{Paid by the date?}
  D -->|Yes| N[Next period runs to next year's date]
  D -->|No| X[past due for grace days, then unpaid: invoice cancelled]
```

### 6.3 Fixed dates: periods, start, renewal

**`Billing::TermEnd`** (new value object, built from a price and the platform time zone). It answers: the first end after an anchor, the next end after a given end, the length of the term the anchor falls in (for proration), the days left, and whether sale is closed. All sums are in the platform's time zone and the end date means the end of that calendar day, so the stored end is the start of the next day in that zone, converted to UTC. A February 29 date ends on February 28 in non-leap years (Rails date clamping), as `Periods` already relies on.

**`Periods`**: for a fixed-date price, `starts_at(sequence)` is the anchor for the first period and the previous end after it; `ends_at(sequence)` is the first end after the anchor plus one year per later sequence. Length-based prices are untouched. A one-time season has only sequence 0.

**Start** (`Subscriptions::Start`): for a fixed-date price the first period ends on the date. A one-time season sets Pay's `ends_at` to that end at once. The term's `unit_amount_cents` is always the full price (renewals must never charge a prorated amount), while the first order's line carries the prorated or full first-term amount.

**First-term amount.** Worked out on the server when the order is placed, from the platform date: prorated by calendar days left over days in the term, rounded half up to the cent, at least one day's share and at most the price. The term length for a repeating price is from the day after the previous end to this end; for a one-time season it is `term_starts_on` to `term_ends_on`. A buyer before the start date pays the full price and access begins at purchase. A client-supplied amount is never trusted: `Orders::Place` recomputes it for a fixed-date price and refuses a mismatch.

**Sale closing.** `Price#purchasable?` is false after a one-time season's end date. With fewer than `min_days_left` days left, a one-time season is closed, and a repeating price applies its `short_first_term` rule (`next_term` starts a term that ends on the date after the next one, at full price).

**Renewal.** Unchanged for a repeating term: `GenerateRenewal` makes the invoice at the full price within the lead days, reminders run a week and a day ahead, paying early or in time moves the subscription on. The invoice is held until the renewed term's grace ends (the new term's start plus grace days), so a payment during grace still buys the term; this corrects an earlier draft that held it to the term's end, which contradicted story 7.13 and decision 5. `Advance` is unchanged except that at the lapse of a fixed-date term it cancels the open invoice (decision 5), so `Renew`'s restart path is not taken for fixed dates.

**Grace.** Grace days belong to a repeating renewal only: unpaid at the end date, the subscription is `past_due` for the plan's grace days after that date and keeps access. A one-time season has no renewal, so no grace.

**Plan change.** `PlanChangeCheck` refuses a move now on a fixed-date term and a move to a price with a different term rule. A move from the next period is allowed between repeating prices with the same month and day.

### 6.4 Seats: engine

- **`Seats::Invite`** (term lock held): checks the payer, capacity (active plus invited under capacity), no duplicate, no block, and creates the assignment and the invitation. A second request at the same time sees the lock and fails the capacity check, so the household can never exceed its capacity.
- **`Seats::Claim`**: the invitee (matched by token and signed in as, or signed up as, the invitee) takes the seat inside the term lock. Refused if the person already holds a seat of this plan, if the invitation ended, or if the subscription has ended. It sets the person, `active` and `joined_at`, and queues `SyncEntitlementJob` for the term.
- **`Seats::Release`** (leave, remove, decline, expiry, withdrawal): ends the assignment with its reason and calls `ReleaseAll` on the seat's entitlement. Owned memberships are removed silently, adopted ones stay. Safe to repeat.
- **`Seats::Converge`** runs inside `Entitlements::Sync` after the term's entitlement converges: creates a seat entitlement for each active assignment, copies status and dates, reconciles or releases its grants through the existing `Reconcile` and `ReleaseAll`, and ends assignments when the subscription ended (reason `subscription_ended`). A failure in one seat is reported and retried; the others still apply, and it never touches the payment, as `Sync` already guarantees.
- **Renewal with quantity.** `GenerateRenewal#invoice_line_item` uses the seat quantity (Pay's `quantity` for a per-seat plan, 1 otherwise) with the term's unit amount. `Start` passes the line quantity to `subscribe`. `CheckoutsController` allows a quantity above 1 for a per-seat plan only, between its limits.
- **`Subscriptions::ChangeSeats`** mirrors `ChangePlan`: `request` (from the next period, guarded by seats in use, applied by `GenerateRenewal` like `ChangePlan.apply`), `now` (invoice for added seats times the fraction of the term left, `pending_seat_order`, applied when paid in `Subscriptions::OrderPaid`), and `withdraw`. A raise now never lowers anything, and a lower is never immediate. The prorated fraction is time left over the full term, so it holds for a partial first fixed-date term.

### 6.5 Checkout and pricing

- **Checkout screen.** For a per-seat plan: a seat count (default the minimum) and a total that updates. For a household plan: a line "Covers up to N people". For either: "I take a seat" ticked. For a fixed-date price: a note "Ends on <date>" and, when it differs from the price, "Today you pay $X, a share of $Y". The renewal method and addresses steps are unchanged.
- **Agreements.** The existing gate is unchanged: the payer accepts the plan's purchase agreements through the shared agreement modal and checkbox (`agreement-mechanism`), enforced in the screen and again in `Orders::Place`. Seat holders accept no purchase agreement, because they buy nothing. A new person signs up through the platform's normal sign-up agreements. The claim page carries a plain-language notice instead, with no acceptance record. If the platform later wants a household terms agreement it is one more targeted agreement through the same mechanism.
- **Tax.** Tax is on the line total for the payer's billing address. A seat increase invoice and each renewal use the address of the payer's last invoice. A prorated first term is taxed on the prorated amount. Seat holders' addresses play no part. The tax reports need no change: a seat line is an ordinary line with a quantity.
- **Refunds.** As today, a refund records money returned and does not change access. A steward who wants fewer seats uses a "set seat count" correction on the subscriber page, which applies from the next period and never removes a person who holds a seat. The correction and the refund are in the audit trail.
- **Hosted billing.** Both features ride the same platform-bound records. A hosted platform that has accepted its hosted platform billing agreement and its local billing agreement can sell seat and fixed-date plans to its own people with local methods (section 2). The new jobs skip a platform for which `HostedBilling.permits?(:billing)` is false, as the renewal jobs do. Hosting tier plans (those with hosted access metadata) are excluded, so nothing here touches tenant provisioning.

### 6.6 Jobs and schedule

All on the billing queue, registered in `config/sidekiq_scheduler.yml` under the `better_together:billing:` prefix, each safe to repeat, each skipping a platform with billing off.

- `ExpireSeatInvitationsJob`, hourly: ends invitations past `valid_until` (reason `expired`), frees the seat, tells the manager once.
- `RedactEndedSeatInvitationsJob`, daily: replaces the email of invitations ended more than 30 days ago.
- `RemindSeasonEndsJob`, daily 14:40 UTC: a week and a day before the end of a term that will not renew (a one-time season, or a repeating term with a cancellation set), telling the payer and, for seats, each active holder.
- Existing jobs gain behaviour only: `GenerateRenewalsJob` (quantity, fixed-date invoice hold), `AdvanceSubscriptionsJob` (cancel the open invoice at a fixed-date lapse), `SyncEntitlementJob` (converge seats), `LapseEntitlementsJob` (seat entitlements follow the term's).

### 6.7 Notifications

New kinds in `Billing::Notifications::Catalog`, with two new audiences in `Recipients`: `household_manager` (the payer of the term) and `seat_holder` (the active holders of a term, or the one named by the subject). None is critical. Each carries names, dates and a link, never an invitee's email beyond the manager's own screen.

| Kind | Told | When |
|---|---|---|
| `seat_invited` | invitee, by email through the invitation mailer (not the in-app notifier, since there may be no account) | invitation sent or resent |
| `seat_joined` | household manager | an invitee claimed |
| `seat_declined` | household manager | an invitee declined |
| `seat_invitation_expired` | household manager | an invitation expired |
| `seat_left` | household manager | a holder left |
| `seat_removed` | seat holder | the manager removed them |
| `household_ending` | seat holder | the subscription was cancelled, with the end date, and a link to buy their own plan |
| `seat_count_changed` | household manager, seat holders | a raise was paid or a lower applied |
| `season_ending` | buyer, seat holders | a week and a day before a non-renewing term ends |

The existing `subscription_renewing`, `renewal_overdue` and `subscription_canceled` kinds cover repeating fixed-date renewals unchanged.

### 6.8 Screens and DOM ids

Billing off or the feature gate off answers 404 (the repo's "billing off is inert" rule). Ids are static kebab-case strings, as on the subscription page, locked by `spec/dom_contracts`.

| Screen | Where | Key ids |
|---|---|---|
| Plan form, seat settings | `/:locale/billing/plans/:id/edit` | `plan-seat-mode`, `plan-seats-included`, `plan-seats-max` |
| Price form, term end | `/:locale/billing/products/:id/prices/new` and the plan's price form | `price-term-end-kind`, `price-term-ends-on`, `price-term-starts-on`, `price-term-repeats`, `price-short-first-term`, `price-min-days-left` |
| Catalog card and detail | `/:locale/billing/catalog` | `plan-seat-note-<id>`, `price-term-note-<id>` |
| Checkout | `/:locale/billing/checkout/new` | `checkout-seat-count`, `checkout-take-seat`, `checkout-term-note`, `checkout-first-term-amount` |
| Subscription page, term line | `/:locale/billing/subscriptions/:id` | `subscription-term-ends`, `subscription-term-renews` |
| Household page (manager) | `/:locale/billing/subscriptions/:id/seats` | `subscription-seats`, `subscription-seats-title`, `subscription-seats-capacity`, `subscription-seats-list`, `seat-row-<id>`, `seat-invite-form`, `seat-invite-email`, `seat-invite-btn`, `seat-remove-btn-<id>`, `seat-resend-btn-<id>`, `seat-withdraw-btn-<id>`, `seat-leave-btn` |
| Seat count form | on the household page | `subscription-seat-count-form`, `subscription-seat-count-select`, `subscription-seat-count-when-now`, `subscription-seat-count-when-next`, `subscription-seat-count-btn`, `subscription-seat-count-withdraw-btn` |
| Seat claim | `/:locale/billing/seat_invitations/:token` (or the existing invitations landing, see section 10) | `seat-claim-page`, `seat-claim-summary`, `seat-claim-accept-btn`, `seat-claim-decline-btn` |
| My access (seat holder) | `/:locale/billing/entitlements` | `entitlement-seat-note-<id>`, `entitlement-seat-leave-btn-<id>` |
| Subscriber detail (steward) | `/:locale/billing/subscribers/:id` | `subscriber-seats`, `subscriber-seats-capacity`, `subscriber-seats-filled`, `subscriber-seats-invited`, `subscriber-term-ends` |

New routes in `config/routes/billing.rb`: `resources :seats, only: %i[index create destroy]` nested under `subscriptions` with member `resend`, and `leave` for the holder; `resource :seat_count, only: %i[update destroy]` nested under `subscriptions`. Both are named in the matrix routes table.

### 6.9 Localization

All static text is I18n under `better_together.billing.seats.*`, `better_together.billing.fixed_terms.*` and the new notification keys, in en, es, fr and uk, with `bin/dc-run bin/i18n` passing (normalize, then check). There is no new person-written text: the household is named "Household of <manager's display name>", so no new Mobility attribute is added and the localized attribute diagram does not change. If a household name is wanted later it is a translated string typed `string`, with `bin/export_localized_attributes` run. Dates use `I18n.l` in the platform time zone. es, fr and uk text is written by us and needs native review, as the repo's other billing copy does.

### 6.10 Migration plan

New migrations, never edits to unreleased ones, each idempotent as the repo requires (guards for `table_exists?`, `column_exists?`, `index_name_exists?`, `foreign_key_exists?`, `check_constraint_exists?`), additive and reversible:

1. `add_fixed_date_terms_to_better_together_billing_prices`: the six price columns, a CHECK that a fixed date is present exactly when the kind is `fixed_date`.
2. `add_seat_settings_to_better_together_billing_products`: `seat_mode` (default `none`), `seats_included`, `seats_max`.
3. `create_better_together_billing_seat_assignments` using `create_bt_table :billing_seat_assignments`, the composite foreign key to the term and platform, and the partial unique indexes.
4. `add_seat_assignment_to_better_together_billing_entitlements`: the column, the unique index, and the replacement CHECK (guarded drop then add, in one transaction).
5. `add_seat_changes_to_better_together_billing_subscription_terms`: `pending_seat_count`, `pending_seat_order_id`.

Existing rows keep today's behaviour (`length`, `none`). The down path of migrations 3 and 4 refuses while a live seat entitlement exists and says which rake task releases them first. No data move is needed.

### 6.11 Federation, API and MCP

None for either feature. Billing has no API, MCP or federation surface, and seat data is never federated. If a billing API arrives later it must read seats through the same policies and scope, and its probe is added to the contract then.

## 7. Access contracts

Procedure from the `ce-access-contract` skill and `docs/developers/access_contracts.md`: edit the contract rows first, add the probe, regenerate the snapshot, then the docs and diagrams, then run the drift spec. Phases 1 and 2 (fixed dates) change no policy and no `authorize` line, so each PR says `access contract: unchanged because <reason>`. The phases that add a policy, controller or probe update the contract in the same PR.

### 7.1 The format, quoted

A subsystem file lists `resources:`. Each resource has `model`, `policy`, `classification`, `title`, `states`, `permissions`, `controllers`, ordered `rules` ending in `default_deny`, and `actions:`. Each action has `states` and ordered `rows`; the first row that matches the persona and state wins. This is the existing subscription term entry, abridged:

```yaml
  billing_subscription_term:
    model: BetterTogether::Billing::SubscriptionTerm
    policy: BetterTogether::Billing::SubscriptionTermPolicy
    classification: financial
    title: Billing subscription term
    states: [any, own, someone_elses, new]
    permissions: [manage_platform]
    rules:
    - id: own_record
      question: Does the actor own the record (buyer, payer or requester)?
      on_yes: allow
    - id: default_deny
      question: Nothing above matched
      on_yes: deny
    actions:
      cancel:
        states: [own, someone_elses]
        rows:
        - states: [own]
          personas: [record_owner]
          outcome: allow
          rule: own_record
          reason: The buyer reaches their own subscription term.
        - states: [someone_elses]
          personas: [anonymous, signed_in_non_member, platform_manager, platform_steward]
          outcome: deny
          rule: default_deny
          reason: Belongs to another person.
```

Outcomes are `allow`, `deny`, `conditional` (with `condition` and a probe `fixture`), `undecided` and `na`. A known gap is a `deviation` plus a `decisions:` entry. Personas and states are a fixed vocabulary in `personas.yml`.

### 7.2 Vocabulary additions

Two personas are added to `config/access_contracts/personas.yml` (status active, probed through `world.user_for`): `household_manager` (the payer of the subscription the seat belongs to) and `seat_holder` (the person occupying that seat). No state is added: seat records use `own_platform`, `other_platform`, `any` and `new`, and the relationship to the record is carried by the persona. `record_owner` and `blocked_user` are `na` for seat resources. The existing pending persona `support_grantee` (break-glass) is used with outcome `pending`.

### 7.3 New resource: billing_seat_assignment

Classification `personal` (a person's membership in a paid group), so no standing role may read it. Permissions: none new; the household manager is identified by being the payer, and stewards by `manage_platform` for the count summary only. No role or permission seed changes.

| Action | household_manager | seat_holder | platform_manager, platform_steward | anonymous, signed_in_non_member, community personas | support_grantee |
|---|---|---|---|---|---|
| index (a household's seats) | allow | allow, own seat only (scope) | deny | deny | pending |
| show | allow | allow, own seat only | deny | deny | pending |
| create (invite) | allow | deny | deny | deny | pending |
| remove (end another's seat) | allow | deny | deny | deny | pending |
| leave (end own seat) | deny (not a holder; a manager who holds a seat acts as seat_holder) | allow | deny | deny | pending |
| resend, withdraw invitation | allow | deny | deny | deny | pending |
| summary (counts only, class level) | allow | deny | allow | deny | pending |
| update, destroy | deny | deny | deny | deny | deny |
| scope | the household's seats | own seat | none | none | pending |

Every `other_platform` row is deny for everyone, including the host's stewards. The summary row returns counts through a separate service and never loads assignments, so a steward policy that can list nothing is what the probe checks.

### 7.4 New resource: billing_seat_invitation

Classification `personal` (it holds the invitee's email). The token landing is allowlisted in the controller allowlist because access is the unguessable token plus a check that the invitee matches, like `better_together/invitations#show` today.

| Action | household_manager | seat_holder | platform_manager, platform_steward | others |
|---|---|---|---|---|
| create | allow | deny | deny | deny |
| resend | allow | deny | deny | deny |
| destroy (withdraw) | allow | deny | deny | deny |
| show, accept, decline | token flow, allowlisted (invitee checked against the signed-in person) | | | |
| scope | the manager's own pending invitations | none | none | none |

### 7.5 Changed resources

| Resource | Change | Rows |
|---|---|---|
| `billing_subscription_term` | New actions `seats` (open the household page), `change_seats` and `steward_seat_counts`. | `seats`, `change_seats`: record owner (the payer) allow, everyone else deny. `steward_seat_counts`: platform_manager and platform_steward allow through `manage_billing?`, noted that it returns counts only. Existing BL-1 (stewards read subscriptions) is unchanged and no seat data is added to what it covers. |
| `billing_entitlement` | Seat entitlements have the seat holder as beneficiary. | No row changes: `own` still returns what the person holds, `allowances` stays steward-only. The probe adds a seat entitlement fixture to prove a steward cannot list another person's seat entitlement through `index`. |
| `billing_plan`, `billing_price` | New attributes only (seat settings, term end). | No policy change; the existing rows already restrict create and update to `manage_billing?`. The contract entry is unchanged and the PRs say so. |

### 7.6 Draft YAML for the new resources (to paste in phase 3)

The communities contract uses a compact flow style for rows and billing uses expanded rows; both parse. This is the compact form.

```yaml
  billing_seat_assignment:
    model: BetterTogether::Billing::SeatAssignment
    policy: BetterTogether::Billing::SeatAssignmentPolicy
    classification: personal
    title: Billing seat assignment
    states: [any, new, own_platform, other_platform]
    permissions: [manage_platform]
    controllers: [better_together/billing/seats]
    rules:
      - {id: household_payer, question: "Is the actor the payer of the subscription the seat belongs to?", on_yes: allow}
      - {id: own_seat, question: "Is the actor the person holding this seat?", on_yes: allow}
      - {id: steward_counts, question: "Is the actor a platform manager or steward asking only for seat counts?", on_yes: allow}
      - {id: default_deny, question: "Nothing above matched", on_yes: deny}
    actions:
      index:
        states: [any]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer lists the seats of their own household."}
          - {personas: [seat_holder], outcome: allow, rule: own_seat, reason: "A holder sees their own seat only, through the scope."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "Household members are personal data; stewards see counts only."}
      create:
        states: [new]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "Only the payer invites."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "Inviting needs to be the payer of that subscription."}
      remove:
        states: [own_platform, other_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {states: [own_platform], personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer removes a holder of their household."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "No standing role removes a person from a household."}
      leave:
        states: [own_platform, other_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {states: [own_platform], personas: [seat_holder], outcome: allow, rule: own_seat, reason: "A holder may always leave."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "Only the holder leaves their own seat."}
      summary:
        states: [any]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer sees their own counts."}
          - {personas: [platform_manager, platform_steward], outcome: allow, rule: steward_counts, reason: "Stewards see capacity, filled and invited counts, never names or emails."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "Seat counts belong to the payer and the platform's billing managers."}
      scope:
        states: [own_platform, other_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {states: [own_platform], personas: [household_manager, seat_holder], outcome: allow, rule: household_payer, reason: "A payer sees the household; a holder sees their own seat."}
          - {personas: [support_grantee], outcome: pending}
          - {outcome: deny, rule: default_deny, reason: "No standing role reads household membership."}

  billing_seat_invitation:
    model: BetterTogether::Billing::SeatInvitation
    policy: BetterTogether::Billing::SeatInvitationPolicy
    classification: personal
    title: Billing seat invitation
    states: [any, new, own_platform, other_platform]
    permissions: []
    controllers: [better_together/billing/seats]
    rules:
      - {id: household_payer, question: "Is the actor the payer who sent the invitation?", on_yes: allow}
      - {id: default_deny, question: "Nothing above matched", on_yes: deny}
    actions:
      create:
        states: [new]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "Only the payer invites."}
          - {outcome: deny, rule: default_deny, reason: "Invitations carry an invitee email; only the sender sees it."}
      resend:
        states: [own_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer resends their own invitation."}
          - {outcome: deny, rule: default_deny, reason: "Only the sender resends."}
      destroy:
        states: [own_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer withdraws their own invitation."}
          - {outcome: deny, rule: default_deny, reason: "Only the sender withdraws."}
      scope:
        states: [own_platform, other_platform]
        rows:
          - {personas: [record_owner, blocked_user], outcome: na}
          - {states: [own_platform], personas: [household_manager], outcome: allow, rule: household_payer, reason: "The payer sees their own pending invitations."}
          - {outcome: deny, rule: default_deny, reason: "Invitee emails are personal data; no standing role reads them."}
```

### 7.7 What is privately held, and who may see it

- **Household member list.** Visible to the payer (names as display names) and, for each holder, to that holder (their own seat only). Not visible to stewards, platform operators, other households, or other seat holders. Stewards see counts.
- **Invitees' emails.** Visible to the payer who typed them, only while the invitation is pending, and redacted 30 days after it ends. Not in notifications to anyone else, not in logs (the notification receipts carry no email), not in the steward screens.
- **Billing addresses and amounts.** Unchanged: the payer's, read by the payer and by stewards under BL-1. Seat holders never see them.
- **Break-glass.** A support grantee reading a household list is a separate, audited, expiring, member-visible grant. It does not exist, so the contract cells are `pending` and nothing reads the list. If the platform wants it, it is its own change.
- **Steward operate versus disclose.** A steward can operate a household's subscription (waive, extend grace, cancel, set count) because that is billing. They cannot disclose who is in it. This is the contract's rule that operate, safety review and disclose are separate things.

### 7.8 Probe, snapshot, docs, diagrams

- Add `BillingSeatAssignmentProbe` and `BillingSeatInvitationProbe` to `spec/support/access_contract/billing_resources.rb` and to `BILLING_PROBES`, based on `BillingBuyerBase`. Fixtures: a term with a payer and an active seat, a second household on `other` platform, a pending invitation. Add `household_manager` and `seat_holder` to `world.user_for` in `spec/support/access_contract/world.rb`. Extend `BillingSubscriptionTermProbe` with the three new actions and `BillingEntitlementProbe` with a seat entitlement fixture.
- Policies: `SeatAssignmentPolicy` and `SeatInvitationPolicy` (both `OwnerPolicy` subclasses), and three new methods on `SubscriptionTermPolicy`. Controller `better_together/billing/seats` and `seat_counts` are added to the contract's `controllers:` list; the token landing is added to the allowlist with its reason.
- Regenerate: `bin/dc-run env ACCESS_SNAPSHOT=write bundle exec prspec spec/access_contract/probe_spec.rb`, then `bin/dc-run bash -c 'cd spec/dummy && bin/rails better_together:access:docs'`, then `bin/render_diagrams`, then `bin/dc-run bundle exec prspec spec/access_contract` until green. The generated page and the decision-tree diagrams (`access_contract_billing_seat_assignment_decision_tree.mmd` and the invitation one) are committed. Run `better_together:access:check` and `better_together:access:verify`.
- A red drift spec means the contract or the policy is wrong, and the maintainer decides which.
- Surfaces not probed by Pundit (view `if` gating, jobs, mailers) are listed in the PR as unverified until a probe exists.

## 8. Implementation plan

Seven phases after this one. Each is one pull request stacked on the previous one (the first on `feature/billing`), as one linear chain and as a GitHub native stack with the stack id in the titles, following the billing chain rule. Each phase is reviewed before the next begins. Every phase leaves the branch green and every new screen ships its four locales, DOM contract, screenshots and the diagrams for any new table. Work in a worktree off freshly fetched `github/feature/billing`; run specs with `bin/dc-run`, `prspec` with at most three workers and one run at a time.

**Rollout and flags.** Two feature gates are added to `config/feature_gates.yml` in phase 1 and phase 3 (`billing_fixed_date_terms`, `billing_household_seats`), default rollout `alpha`, so the new form fields, checkout controls, routes and screens answer 404 or stay hidden until a platform turns them on. Existing plans and prices behave exactly as today when the columns hold their defaults.

### Phase 1: the fixed-date engine (no screens)

- **Scope.** Price columns and validations, `Billing::TermEnd`, `Periods` rule, `Start` (end date, full unit amount), first-term amount in `Orders::Place` (server recomputed), `Price#purchasable?`, `Advance` cancelling the open invoice at a fixed-date lapse, invoice hold, plan change refusals.
- **Files.** `app/models/better_together/billing/price.rb` (and a `FixedDateTerms` concern), `app/services/better_together/billing/term_end.rb`, `periods.rb`, `subscriptions/start.rb`, `subscriptions/advance.rb`, `subscriptions/generate_renewal.rb`, `subscriptions/plan_change_check.rb`, `orders/place.rb`, one migration, `config/feature_gates.yml`.
- **Tests.** Unit: `term_end_spec` (timezone, leap day, daylight saving, proration rounding, minimum days), `periods_fixed_date_spec`, `price_fixed_date_spec` (validations, immutability). Service: `start_fixed_date_spec` (one-time season gets `ends_at`, repeating does not), `advance_fixed_date_spec` (grace, lapse cancels invoice), `generate_renewal_fixed_date_spec`, `order_place_fixed_date_spec` (client amount refused). Request: checkout refuses an ended season. Characterization specs first proving length-based plans are unchanged.
- **Docs.** Update `subscriptions_and_renewals.md` and `plan_catalog.md`; a `billing_fixed_date_term_flow.mmd` diagram and a price model change in the Mermaid model, rendered with `bin/render_diagrams`.
- **Access contract.** Unchanged because no policy, scope or authorize line changes; the PR says so. Snapshot must stay identical.
- **Risks and rollback.** Period maths touches renewals of every plan. The characterization specs and the existing renewal and periods specs are the guard, and the change is behind the price kind. Rollback: revert the PR; the migration is additive and the down path drops the columns.

### Phase 2: fixed-date screens and notices

- **Scope.** Price form fields, catalog and plan detail text, checkout note and first-term amount, subscription page "ends on" and "renews on", hidden cancel for a one-time season, subscribers list and detail, `RemindSeasonEndsJob`, notification kind `season_ending`, seed demo season and yearly term in the seed catalog.
- **Files.** `prices_controller` and the price form partials, `catalog/_price.html.erb`, `checkouts/new.html.erb` and `CheckoutsController`, `subscriptions/show`, `subscribers/show`, locale files in four languages, `notifications/catalog.rb`, `jobs/remind_season_ends_job.rb`, `config/sidekiq_scheduler.yml`, `billing_seed_catalog` seeds.
- **Tests.** Request specs for the form and catalog; DOM contract `spec/dom_contracts/billing_fixed_date_prices_spec.rb` and `billing_fixed_date_checkout_spec.rb`; feature specs `billing_fixed_date_terms_spec` (stories 7.1 to 7.10, 7.16) and `billing_fixed_date_renewal_spec` (7.11 to 7.15); screen sweep and axe cover the new ids; `bin/dc-run bin/i18n`.
- **Docs.** Screenshots (desktop and mobile, plain and annotated) through `spec/docs_screenshots/better_together/billing_fixed_date_journeys_spec.rb`, scrolled into frame and opened to confirm; stories doc rows 7.x marked built; matrix rows F9a to F9j filled; the `ce-pr-docs` procedure.
- **Access contract.** Unchanged because no policy changes (the price and subscription screens use existing policies). State it in the PR.
- **Rollout.** Gate `billing_fixed_date_terms` off; turn on for the dev app and walk stories 7.1 to 7.16 by hand before asking for review of the next phase.
- **Risks and rollback.** Date wording in four languages and timezone display are the user-visible risks; native review of es, fr and uk is requested in the PR. Rollback: turn the gate off (data stays).

### Phase 3: the seat engine and the contract (no invitations yet)

- **Scope.** Plan seat settings and validations, `SeatAssignment` model and state machine, seat entitlements (`seat_assignment_id`, CHECK), `Seats::Converge`, `Reconcile` skip for seat plans, the payer's own seat at checkout, `Release`, plan change guards and moving seats on plan change, entitlement `ForPerson` and `Holdings` seeing seat entitlements, the person-deletion inventory entries, the access contract, policies and probes. A household with only the payer's seat works end to end here.
- **Files.** `models/.../seat_assignment.rb`, `models/concerns/.../seat_plans.rb`, `services/.../seats/{converge,release,capacity}.rb`, `entitlements/sync.rb`, `entitlements/reconcile.rb`, `entitlements/for_person.rb`, `plans/holdings.rb`, `subscriptions/change_plan.rb`, `subscriptions/plan_change_check.rb`, `policies/.../seat_assignment_policy.rb`, `subscription_term_policy.rb`, `config/access_contracts/billing.yml` and `personas.yml`, `spec/support/access_contract/*`, three migrations, `config/person_deletion_inventory.yml`, `config/feature_gates.yml`.
- **Tests.** Unit: `seat_assignment_spec`, `seat_plans_spec`, `seats_converge_spec` (grants apply per holder, adopted membership kept on release, quota allowance per holder, idempotent, one failing seat does not stop others), `seats_capacity_spec` (concurrent invites cannot exceed capacity), `entitlement_seat_source_spec` (CHECK, unique indexes). Characterization: a solo plan's entitlement and renewal are unchanged. Access contract drift and probe specs. Migration spec for idempotence (run twice).
- **Docs.** Seat model and lifecycle diagrams (`billing_seat_model.mmd`, `billing_seat_lifecycle_state.mmd`) rendered; `entitlements_and_allowances.md` and `subscriptions_and_renewals.md` updated; generated access contract page and decision trees.
- **Access contract.** Updated in this PR as section 7: resources, personas, probes, snapshot, docs, diagrams. List decisions added or closed in the PR body.
- **Risks and rollback.** `Entitlements::Sync` is on the payment path for every plan, so the change is behind `seat_mode != none` and the existing sync specs run unchanged. Rollback: revert; the down migration refuses while seat entitlements exist, and `rake billing:seats:release_all` releases them first.

### Phase 4: invitations and claiming

- **Scope.** `SeatInvitation`, `Seats::Invite`, `Claim`, expiry and redaction jobs, the invitation mailer in four languages, the claim landing (existing invitations landing reused if it accepts the subclass, else a thin billing route), block checks, one-seat-per-plan check, sign-up through the normal flow then claim.
- **Files.** `models/.../seat_invitation.rb`, `services/.../seats/{invite,claim}.rb`, `jobs/{expire_seat_invitations,redact_ended_seat_invitations}_job.rb`, mailer and views, `controllers/.../seats_controller.rb` (create, resend, destroy), `seat_invitation_policy.rb`, `config/routes/billing.rb`, contract rows for the invitation resource and allowlist.
- **Tests.** Unit and service specs for invite limits, duplicates, blocks, expiry, claim races (two claimants, one seat), already holding the same plan elsewhere; request specs for create, resend, withdraw, cross-household refusal; mailer spec per locale; job specs.
- **Docs.** Notification catalog and flow docs, the matrix routes table.
- **Access contract.** Invitation resource added and probed; allowlist entry for the token landing with reason.
- **Risks and rollback.** Email delivery and invitation tokens are the exposure: tokens are secure random, platform-scoped (`redeemable_on`), logged by id only. Rollback: revert; pending invitations are withdrawn by the down task.

### Phase 5: seat screens

- **Scope.** Household page for the manager, claim page, "My access" seat notes and Leave, steward counts on the subscriber page, the checkout "I take a seat" control for household plans, catalog text, notifications (`seat_joined`, `seat_left`, `seat_removed`, `seat_declined`, `seat_invitation_expired`, `household_ending`) with the new `Recipients` audiences.
- **Files.** Views under `billing/seats/`, `subscriptions/show`, `entitlements`, `subscribers/show`, `catalog`, `checkouts`, locale files, `notifications/{catalog,recipients}.rb`.
- **Tests.** DOM contracts `billing_seats_spec`, `billing_seat_claim_spec`; feature specs `billing_household_seats_spec` (6.2 to 6.5, 6.11, 6.14, 6.15, 6.19, 6.22, 6.27) and `billing_household_invites_spec` (6.6 to 6.10, 6.12, 6.13); request specs; notification specs; screen sweep and mobile width at 320 and 390 in four locales.
- **Docs.** Screenshots through `billing_household_journeys_spec.rb`, plain and annotated, desktop and mobile; stories 6.x marked built; matrix rows F8a to F8j.
- **Access contract.** Steward counts and household page rows already drafted; regenerate snapshot after the screens are routed, as the controllers are now on the `controllers:` list.
- **Rollout.** Gate `billing_household_seats` on in the dev app; walk 6.x by hand.
- **Risks and rollback.** Privacy leaks in views (an email or name shown to the wrong person) are the main risk; the DOM contracts and request specs assert what each persona does and does not see. Rollback: gate off.

### Phase 6: per-seat pricing, seat changes, proration

- **Scope.** Per-seat quantity at checkout and in `Start`, renewal quantity, `Subscriptions::ChangeSeats` (next period, now with invoice and `pending_seat_order`, withdraw), the downgrade-style guard, proration with quantity in `ChangePlan`, steward "set seat count" correction, tax on quantity, `seat_count_changed` notice.
- **Files.** `checkouts_controller.rb`, `checkout` services, `subscriptions/{start,generate_renewal,order_paid,change_plan}.rb`, `subscriptions/change_seats.rb`, `seat_counts_controller.rb`, views, locales, the subscriber page.
- **Tests.** Service specs for proration arithmetic (including a partial first fixed-date term and a leap year), pending order applied when paid and withdrawn, lowering refused below seats in use, concurrent raise and lower; tax request specs (NL, QC, none) for quantity lines; feature spec `billing_household_changes_spec` (6.4, 6.16 to 6.18, 6.20, 6.21, 6.24 to 6.26); orders and refunds specs showing refund leaves access unchanged.
- **Docs.** `plan_change.md` and `subscriptions_and_renewals.md` updated, screenshots, matrix rows F8k to F8m.
- **Access contract.** `change_seats` rows already in section 7; regenerate.
- **Risks and rollback.** Money maths: every formula has a table-driven spec with cents asserted, and the seat invoice reuses the renewal's tax and order path rather than a new one. Rollback: gate off for per-seat plans; household flat plans are unaffected.

### Phase 7: rollout and closure

- **Scope.** Seed catalog entries (a household plan, a per-seat plan, a season plan, a yearly fixed-date plan), the dev walk of every F8 and F9 row, matrix rows moved to done (`Y`) with their walk marks, the stories doc and `mvp_definition.md` updated, the gates' default rollout reviewed, the assessment refreshed.
- **Tests.** The full billing feature suite, the screen sweep in four locales, `bin/check_billing_matrix`, access contract specs, `bin/i18n`.
- **Access contract.** Final check only; `better_together:access:check` and `verify` clean.
- **Risks and rollback.** None beyond the earlier phases; this changes docs, seeds and flags.

## 9. Browser coverage matrix additions

When each phase lands, its rows replace the two TODO rows in section F of the matrix. `bin/check_billing_matrix` fails if a row names a spec file that does not exist, so a row is added in the same PR as its spec, and until then the TODO rows stay (with names that do not end in `_spec`). New resources `seats` and `seat_count` are added to the Routes table in phase 4 and 6.

### F8 household or seat memberships

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| F8a | steward | set a plan to household or per-seat, with capacity | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8b | visitor | read that a plan covers N people, or its per-seat price | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8c | buyer | buy a household plan and take a seat | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8d | buyer | buy a per-seat plan and choose how many seats | billing_household_changes_spec | - | docs_screenshots billing_household_journeys |
| F8e | buyer | invite a person by email; resend; withdraw | billing_household_invites_spec | - | docs_screenshots billing_household_journeys |
| F8f | invitee | accept without an account (sign up, then claim) | billing_household_invites_spec | - | docs_screenshots billing_household_journeys |
| F8g | invitee | accept or decline while signed in; expired link | billing_household_invites_spec | - | docs_screenshots billing_household_journeys |
| F8h | seat holder | see what I get and from whose household; leave | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8i | buyer | remove a seat holder | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8j | steward | see seat counts on a subscriber and no names or emails | billing_household_seats_spec | - | docs_screenshots billing_household_journeys |
| F8k | buyer | raise seats now (invoice) and lower from next period | billing_household_changes_spec | - | docs_screenshots billing_household_journeys |
| F8l | buyer | cancel the subscription and see seats end at the date; pay again after a lapse | billing_household_changes_spec | - | docs_screenshots billing_household_journeys |
| F8m | buyer | tax on a seat purchase shown per line (NL, QC, none) | billing_household_changes_spec | - | docs_screenshots billing_household_journeys |

### F9 fixed-date terms

| ID | Role | Action | Spec | Walk | Shots |
|---|---|---|---|---|---|
| F9a | steward | make a fixed-date price (one-time season, repeating); invalid dates refused | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys |
| F9b | visitor | read "ends on" or "renews on" and the late-joiner price | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys |
| F9c | buyer | buy a season part way through at the prorated price | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys |
| F9d | buyer | buy at full price when the steward chose full | billing_fixed_date_terms_spec | - | - |
| F9e | buyer | a season past its end date is not for sale | billing_fixed_date_terms_spec | - | - |
| F9f | buyer | the date is read in the platform's time zone | billing_fixed_date_terms_spec | - | - |
| F9g | buyer | a one-time season shows "ends on" and no cancel; it ends on its date | billing_fixed_date_terms_spec | - | docs_screenshots billing_fixed_date_journeys |
| F9h | buyer | a yearly term renews; pay the invoice; the next term runs to next year's date | billing_fixed_date_renewal_spec | - | docs_screenshots billing_fixed_date_journeys |
| F9i | buyer | a yearly term unpaid at its end date keeps access through the grace, then lapses and the invoice is cancelled | billing_fixed_date_renewal_spec | - | - |
| F9j | steward | the subscribers list shows ends or renews on; move to the same-date price from the next period | billing_fixed_date_renewal_spec | - | docs_screenshots billing_fixed_date_journeys |

Cross-cutting rows G1 to G4 already cover phone width, axe, four locales and DOM contracts for every new screen, through `billing_screen_sweep_spec` and `billing_mobile_width_spec`, which gain the new routes in phases 2, 5 and 6.

## 10. Risks, and still to verify in Phase 1

### Risks

- **Seat swapping and money maths.** Covered above and by table-driven specs (phase 6); the swapping limit is out of scope (section 2).
- **Privacy in views.** An email or name shown to the wrong person is the main risk in phase 5; the DOM contracts and request specs assert what each persona does and does not see.
- **Period maths.** Phase 1 touches renewals of every plan, guarded by characterization specs and a price kind that defaults to today's behaviour.
- **Not run.** No spec, migration or probe was run to write this plan; every reference above was read from the code at the commit named at the top. The YAML in 7.6 was parsed but not run against the drift spec.

### Still to verify in Phase 1

- **"Stage 4 item 1a" (checked in Phase 1).** Not defined anywhere in the repo beyond the two matrix rows. The scope here stands on its own; if the term lives in another document, check against it.
- **Hosting decisions (checked in Phase 1).** Hosted billing gates apply through `HostedBilling.permits?` in jobs, enablement and configuration, not on prices, so fixed-date terms do not bypass them: a fixed-date price is allowed only on a plan with no processor. A hosting tier cannot be told apart in code yet (`hosted_access_level` is a free label on ordinary plans), so that exclusion is not enforced; the one guard `plan_can_take_a_date` is where organisation or hosting-tier purchasers are added or excluded later, with no table change. Original question: confirm in the code that the hosted platform billing agreement and local billing agreement gates (the 2026-11-10 decisions) apply to seat and fixed-date plans as section 2 says, and that nothing in the design blocks adding organisation or hosting-tier purchasers later.
- **Invitation landing.** Whether the existing token landing (`invitations#show`, `accept`, `decline`) and sign-up token session handle a new STI subclass whose invitable is a billing record. Phase 4 starts with a short spike; if it does not work, a thin billing route with the same token rules is used.
- **Email mismatch.** What the existing flow does when a signed-in person's account email differs from the invited email. The plan assumes the token plus a signed-in person is enough, as the direct accept for communities does; confirm in the phase 4 spike.
- **Feature gates (checked in Phase 1).** `config/feature_gates.yml` feeds `FeatureRegistry`; `FeatureGate.enabled?` combines the platform's rollout (`settings['feature_gate_rollouts']`, edited in the platform form) with the actor's level (`access_alpha_features` or `access_beta_features` permissions, or a `FeatureAccessGrant`). `billing_fixed_date_terms` is added with default rollout alpha. Phase 1 has no screens, so nothing reads it yet; Phase 2 screens must.
- **Person deletion.** `config/person_deletion_inventory.yml` mentions no billing tables. Phase 3 adds the seat tables and settles how the payer and seat holder cases behave; the intended behaviour is in story 6.26.

### Phase 1 readings, recorded when built

- `next_term` applies only to a repeating price and only when fewer than `min_days_left` days are left.
- A repeating price takes no `term_starts_on` and its end date must fall within 366 days of today, so the 28-day check in story 7.2 cannot arise and is not built.
- A prorated one-time season needs `term_starts_on`; a `full` one does not.
- Fixed-date prices are stored as yearly recurring prices, so existing schedule comparisons keep working.

### Phase 2 readings, recorded when built

- Stories 7.1, 7.3, 7.6 (ended season not offered), 7.8 (zone note), 7.10 and 7.16 are built as screens; 7.2, 7.4, 7.5, 7.7, 7.9 and 7.11 to 7.15 were built with the engine in phase 1 and are unchanged.
- The date fields on the price form and in the permitted params are available only where the platform has `billing_fixed_date_terms` on for the person. The notes on the catalog, checkout and subscription pages show whenever a date-based price exists, since such a price can only be made with the feature on.
- The checkout total and the tax preview use the first-term amount, the same figure `Orders::Place` charges.
- A one-time season never offers resume (its end date is set when it starts), and the "Continues" line is replaced by the end or renewal line.
- `RemindSeasonEndsJob` runs daily at 14:40 UTC and tells the buyer a week and a day before a date-based subscription ends, whether a one-time season or a yearly term set to stop.
- No billing demo seed catalog exists in the code (the seed catalog holds geography, agreements and tax only), so no demo season or yearly term was seeded. Say if you want one added to a new billing demo packet.
- Rolling a late purchase over into the next full term was added after phase 2 started (see the roll-over section below).

### Roll late purchases over into the next term (built)

A repeating date-based price can offer buyers who join late in the term a way to stay through the next full term too. Example: a membership that runs January 1 to December 31, bought in the fall, can run to the end of the following year.

Decisions, as the owner made them:

- **The window is the number of days left**, set per price in the existing "Stop selling when fewer days are left" field (`min_days_left`). A buyer with that many days or fewer left is offered the roll-over.
- **The steward chooses what is paid.** The price's "someone who joins part way through pays" setting has two new choices: the full price once (`rollover_full`), or a share of the current term plus the full price of the next (`rollover_prorated`).
- **One subscription** runs from the purchase to the end of the next full term. Renewals then carry on from that end on the usual yearly date.
- **The buyer can decline** at checkout. The roll-over is taken by default; declining gives the short, prorated term as before.
- **Repeating prices only.** A one-time season cannot roll over (the form refuses it).

How it is built: two new values of `short_first_term`; a `rolled_over` flag on the order line and on the subscription term (migrations guarded, default false); `TermEnd` and `Periods` carry the flag so every period end after purchase is derived from it. `Orders::Place` recomputes the amount from the buyer's choice and still refuses a mismatched client amount. The legacy `next_term` setting stays as the forced variant with no opt-out.

