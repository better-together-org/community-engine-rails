# Support hub

Plan for structured help requests in Community Engine (issue #2173). It replaces the request handling in `support_access_design.md`, which made support a kind of Joatu request and would have inherited matching, public visibility and manager deletion.

## Decisions

A separate support model. Members ask their own platform's stewards; stewards of a hosted platform ask the operator. A public form protected by the existing bot defence. Incoming email through the existing Rails inbound mail system. People without a session confirm by email before staff see anything. The work builds on the forum (#2502) and notices and following (#2501) branches; merge order is #2502, #2501, then this.

## Stories and acceptance criteria

| Who | Id | Criterion |
|---|---|---|
| Member | SUP-M1 | Opens a request to their platform's support staff, with category and files |
| | SUP-M2 | Sees their own requests, status and replies; replies in the app or by email; can close and reopen |
| | SUP-M3 | Sees no one else's requests and no internal notes |
| Public | SUP-P1 | Files through a public form protected by bot defence and rate limits, without signing in |
| | SUP-P2 | Staff see nothing until the emailed confirmation link is used; unconfirmed requests are deleted after 7 days |
| | SUP-P3 | Views and replies through an expiring private link or by email |
| Email | SUP-E1 | Mail to `support@<platform domain>` creates an unconfirmed request and sends one confirmation |
| | SUP-E2 | Replying to a support email adds to the thread; wrong sender, altered or expired token is refused |
| | SUP-E3 | Automatic mail, hard authentication failures and held content create nothing and get no reply |
| Steward | SUP-S1 | Queue with filters; claim, assign, change status |
| | SUP-S2 | Replies, and writes internal notes the requester never sees |
| | SUP-S3 | Is notified of new requests and replies; notifications carry no message body |
| Hosted steward | SUP-H1 | Asks the operator for help from the hub |
| | SUP-H2 | Escalates a member request as a new linked request, choosing exactly what is copied |
| | SUP-H3 | The member is told it was escalated and when it is resolved |
| Operator | SUP-O1 | Sees only requests addressed to their platform, never the lower thread or its notes |
| All | SUP-X1 | Every view is reachable within 3 clicks of home for its audience |
| | SUP-X2 | Works at 430 px and by keyboard, passes axe, in en, es, fr, uk |
| | SUP-X3 | Every denial proven by policy probe, API spec and browser attempt; no record crosses platforms except by the addressing rule |

## Model

All new, all `PlatformRecord`, subject and body encrypted as `InboundEmailMessage` does.

- `SupportRequest`: origin platform (`platform_id`), recipient platform, requester person (optional), guest name and email, category, subject, status, source (web, public, email), assignee, parent request, confirmed and resolved times.
- `SupportMessage`: request, author (optional for guests), body, kind (reply, internal note, system), source, files.
- `SupportEvent`: append-only record of who did what (ids only): created, confirmed, assigned, status, escalated, viewed by staff.
- Statuses: unconfirmed, open, in progress, waiting on requester, resolved, closed. A requester reply moves resolved or waiting back to open.
- Categories: sign-in and account, membership, content, technical, billing, privacy, other. The form links safety concerns to the existing report flow instead of taking them here.

**Recipient rule** (computed, never chosen in the form): members, guests and email go to their own platform. A support staff member of a hosted platform goes to the operator: an active `PlatformAssociation` with `support` scope (direct edge before delegated, then oldest); with no edge, the local host platform in the same database. A separately installed app has no reachable operator yet, and the screen says so.

## Access rules

| Persona | Sees | May do |
|---|---|---|
| Public without a link | the form | create (unconfirmed) |
| Guest with private link | that one request, no internal notes | reply, close |
| Requester | own requests, no internal notes | reply, close, reopen, attach |
| Other members, community roles | nothing | nothing |
| Support staff of recipient platform | requests addressed to it, all notes | claim, assign, reply, note, status, escalate |
| Support staff of origin platform, when recipient is the operator | that platform's requests to the operator, without operator notes | reply, close |
| Operator staff | requests addressed to their platform only | as recipient staff |
| Any other platform's staff | nothing | nothing |
| Robot and API | same rules as the matching person | same |

Support staff means holders of a new permission `manage_platform_support`, granted to platform steward, platform manager and tech support. If nobody holds it, platform stewards are notified. No one may delete a request; closing is the end state. No access grant, support session or impersonation is part of this work.

## Email and abuse protection

- New `support` route in `InboundEmailResolutionService`, `InboundEmailRoutingService` and `InboundEmailMessage::ROUTE_KINDS`; passes the existing content screening first.
- Replies use `InboundEmailReplyToken`, extended to allow a guest address instead of a person. Support tokens are reusable until the request closes, expire 30 days after the last message, and stay bound to the sender's address.
- Public form: `BotProtectedSubmissions`, `bot_defense_fields`, a `support_request` entry in `BotDefense::Challenge::FORM_CONFIG`, the existing host captcha hook, Rack::Attack limits by address, and a cap on confirmations per email address and per platform. The response is identical whether or not the address has an account.
- Public and email requests take no files. Member files go through content security and quotas.

## Views and how to reach them

"Clicks" counts from the home page, signed in as stated.

| View | Route into it | Clicks |
|---|---|---|
| Support hub (help landing) | footer "Get support" for everyone; user menu "Help and support" | 1 to 2 |
| New request, public or member | hub button; "Trouble signing in?" on sign-in and password pages | 2 to 3 |
| Check your email, confirmed, expired link | form result and email | n/a |
| My requests | user menu, then hub tab | 2 to 3 |
| Request thread | my requests list; notification; email link | 3 |
| Staff queue | user menu "Support queue" with open count; host dashboard tab | 2 |
| Staff request view (assign, note, escalate) | queue row | 3 |
| Ask the operator, and requests to operator | queue tab | 3 |
| Emails: confirm, staff new request, reply, escalated, resolved | mail | n/a |

New navigation entries are installed by an idempotent task for existing platforms (header area untouched, footer item added, stewards can edit it). A click-depth browser spec walks each persona from home.

## Reuse

`ReplyCreator` pattern, `ApplicationNotifier`, `CommentAddedNotifier` preference check, notices mailer layout, `InboundEmailReplyToken`, `MailScreeningService`, `InboundMailAuthentication`, `BotDefense::Challenge`, `PlatformRecordPolicy`, `PlatformAssociation`, `MembershipRequestNotificationService` (recipient lookup), `Reportable`, `PersonDeletionAnonymizer`, `Seeds::Registry`, `Api::ApplicationResource`, Rails generators (`better_together:*`).

## Model audit

| Item | Platform scope | Seed type | API | Policy and contract |
|---|---|---|---|---|
| `SupportRequest` | origin plus recipient; only cross-platform read is "addressed to mine" | full export only, never re-sends mail | yes | new `support.yml` |
| `SupportMessage` | follows request | full export only | yes | same |
| `SupportEvent` | follows request | full export only | read for staff | same |
| Reply token (changed) | unchanged | not exported | none | existing |

Messages are reportable. Account deletion anonymises the requester and keeps the thread; platform deletion removes its requests. Closed requests are kept (no automatic purge). Nothing is sent to third parties.

## Branches and order

- Base `feat/support-hub` off fetched `github/main`, plus the tips of `feat/forum-posts` (#2502) and `feat/notices-and-following` (#2501). Plan committed to `docs/implementation/current_plans/support_hub_plan.md`; draft PR to `main` states the merge order: #2502, #2501, then this.
- Work PRs into the base, one at a time:

| PR | Delivers |
|---|---|
| S1 | Models, migrations, permission, policies, access contract, recipient rule |
| S2 | Member hub, new request, my requests, thread, notifications |
| S3 | Staff queue and request view |
| S4 | Public form, confirmation, guest link, bot and rate limits |
| S5 | Incoming email: new requests and replies |
| S6 | Ask the operator and escalation |
| S7 | Navigation install, click-depth spec, API, seeds, stakeholder guides, full evidence matrix |

Each PR ships its own specs, screenshots and diagrams; S7 only completes the matrix.

## Diagrams and screenshots

- Process (one per audience): member, public, email, steward, hosted steward escalation, operator.
- Flow, with refusals: recipient rule, confirmation, inbound new mail, inbound reply, authorization, escalation, match visibility (Part A).
- Model: support ERD and updated reply token.
- Screenshots: every new and changed view, desktop and mobile, annotated and plain (before and after for changed ones), including empty, error, menu and email states. Specs in `spec/docs_screenshots`, DOM contracts in `spec/dom_contracts`. Each PNG opened and checked, then embedded in the PR.

## Defaults

Public and email requests take no files; bodies are plain text; unconfirmed requests last 7 days; safety reports stay in the report flow; no response-time targets, knowledge base, support communities or task model; no support access grants; no support across separately installed apps.

## Verification

Each criterion has a model, request, policy or job spec and a browser spec naming its id. Mail criteria follow links in captured mail; inbound criteria post raw messages through Action Mailbox. Visibility rules are proven with two platforms and an operator. Each change updates the access contract, diagrams and screenshots it affects.

## Operator steps after merge

Deliver `support@` for each platform domain to the app and test with real mail; run the seed and navigation install tasks on existing installs.
