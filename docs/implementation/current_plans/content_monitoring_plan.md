# Content monitoring plan

Spam and abuse checks for member-written plain and rich text, in the style of upload scanning. Image hash
matching is not part of this work, and malware scanning of uploads stays as it is.

This branch contains `feat/forum-posts` and `feat/notices-and-following` so it covers their text. It merges
after them.

## Design

**Coverage.** A `Monitorable` concern declares the text attributes of posts, replies, direct messages, pages,
communities, profiles, events, offers and requests, upload titles and broadcasts, in every language. A coverage
spec fails when a member-written text attribute is neither monitored nor exempted with a reason.

**Two passes.**

1. In the application, on save: a per-platform `MonitoringRule` list (terms, phrases, link domains; a category;
   low or high severity) plus built-in spam signals (link count, repetition, posting rate), extending
   `ContentSecurity::RuleEngine`. No network calls and no free-form regular expressions.
2. Optional and asynchronous: a job sends text to a provider through the adapter registry. The engine ships a
   generic signed-webhook adapter and its contract. No vendor is built in and the default is none.

**Outcome.** A high-severity match is held until reviewed and the author is told. A low-severity match stays
visible and is queued. Held content is absent from pages, search, notices, email, API, federation and exports
to anyone who is not a reviewer. Notices go out only after the first pass. A provider outage holds nothing
extra; items are marked unscanned and retried.

**Review.** The existing safety queue, cases and reviewer notifications. An automated flag opens a case with no
human reporter. The reviewer sees only the flagged text, not the surrounding conversation, and each reveal is
logged. A false positive can be released.

**Data control.**

| Destination | What may be sent |
|---|---|
| Inside the application | everything |
| Self-hosted provider | everything, including private content |
| Third-party provider | only content shared with others, from members who have each consented. Never direct messages, private posts or private-community content |

- The server operator defines providers, endpoints, secrets and whether each is self-hosted or third party. A
  platform manager only chooses among them, so a third party cannot be relabelled from the web.
- Consent uses the agreements system, is off by default and can be withdrawn.
- Payloads carry the text and an opaque reference: no names, email, address or ids.
- Existing content is not rescanned unless the operator runs a backfill task, local only by default.

## Access rules

| Thing | Who |
|---|---|
| Monitoring rules, provider choice | holders of `manage_platform_safety` on that platform |
| Flagged items, including a flagged direct message | the same reviewers, flagged text only, reveal logged |
| Held content | its author and safety reviewers |
| Provider callback | a valid signature from the configured provider, once |
| Third-party consent | each member, for their own content only |

## Stories and acceptance criteria

| Story | Criteria |
|---|---|
| Safety reviewer: spam and abuse reach me without a report | AC-S3 I manage the list; a match creates one case. AC-S4 I see the flagged text only, release or uphold it, and my reveal is logged |
| Member: severe abuse is stopped, ordinary posts are not | AC-S5 A high-severity match is held, I am told, and it appears nowhere else. AC-S6 A low-severity match stays visible and is queued |
| Platform manager: I add stronger scanning | AC-S7 I choose a provider the operator defined; results arrive asynchronously and act like local ones. AC-S8 Outage, duplicate or forged callbacks cause no wrong hold, release or second case |
| Member: my words are not sent away without my say | AC-S9 Private content never reaches a third party. AC-S10 Nothing of mine reaches a third party without my consent, and withdrawing stops it. AC-S11 Payloads carry no identity. AC-S12 I can read what is checked and where it goes |

Every new or changed view works at 360 px and by keyboard, passes axe, and is translated into `en`, `es`, `fr`
and `uk`. Every new record is platform scoped, with two-platform specs.

## Work PRs

| Id | Content | Criteria |
|---|---|---|
| S1 | Monitorable coverage, rules, local pass, seed type, API | AC-S3, S6 |
| S2 | Holding, review screens | AC-S4, S5 |
| S3 | Provider adapter, signed webhook and callback, retries | AC-S7, S8, S11 |
| S4 | Third-party consent, privacy notice, backfill task | AC-S9, S10, S12 |

## Built in S1

- Nothing is checked on a platform until it has an active rule; adding one also turns on the spam signals.
- An automated report holds which rule matched, never the words. Reviewers read them from the case page, on
  request, and each reading is noted on the case.
- One automated report per record. A closed case reopens only for a new match.
- Diagrams: [local pass](../../diagrams/source/content_monitoring_local_pass.mmd),
  [models](../../diagrams/source/content_monitoring_models.mmd).

## Built in S2

- Held: posts, replies, messages, events, pages, offers, requests, uploads and broadcasts. Profiles,
  communities, agreements and content blocks are queued but never hidden.
- A held record is readable only by its writer, whatever roles the viewer has. It is left out of feeds, the
  sitemap, federation and seed packets (both export kinds).
- Releasing does not send the notices that were held back, except for a broadcast, which is then delivered.
- The writer is told in the application, not by email.
- Files and images are still reachable by their own address while the record is held, unless a scan holds them.

## Built in S3

- [Provider contract](../../developers/systems/content_monitoring_providers.md).
- Only self-hosted providers receive anything until members can consent (S4).
- Scan records hold no words and are not carried in seed packets.
- Hosts schedule `better_together:content_monitoring:retry_unscanned`.

## Built in S4

- Consent to a named third-party provider, recorded with the agreements system; withdrawal keeps the record.
- Third parties receive posts, replies, offers and requests only. Pages and events have other editors.
- Diagram: [what may reach a third party](../../diagrams/source/content_monitoring_third_party_consent.mmd).
- Consent records are not carried in seed packets, so planting can never grant consent.
- Backfill task, watch list only unless the operator asks for the provider.

## Model audit

| Model | Platform scope | Seed type | API | Policy |
|---|---|---|---|---|
| `MonitoringRule` (new) | `PlatformRecord` | `monitoring_rule`; web export for safety reviewers only | `monitoring_rules` | `MonitoringRulePolicy` |
| `MonitoringScan` (new) | `PlatformRecord` | not carried | signed provider callback only | none; no screen or list |
| `Report` (changed: source, digest, held) | `PlatformRecord`, the content's platform | not carried | existing | `ReportPolicy`: automated reports for safety reviewers only |
| `AgreementParticipant` (changed: withdrawal) | `PlatformRecord` | not carried, so planting grants no consent | none | owner only |

## Coverage

| Id | Browser specs | Other specs |
|---|---|---|
| AC-S3 | `features/safety/monitoring_rules_spec.rb` | `models/better_together/content_monitoring_spec.rb`<br>`policies/better_together/report_policy_monitoring_spec.rb`<br>`requests/better_together/api/v1/monitoring_rules_api_spec.rb`<br>`services/better_together/seeds/platform_export_monitoring_spec.rb` |
| AC-S4 | `features/safety/held_content_spec.rb` | - |
| AC-S5 | `features/safety/held_content_spec.rb` | `policies/better_together/held_content_policy_spec.rb`<br>`requests/better_together/api/v1/held_content_api_spec.rb` |
| AC-S6 | `features/safety/monitoring_providers_spec.rb` | `models/better_together/content_monitoring_spec.rb`<br>`policies/better_together/held_content_policy_spec.rb` |
| AC-S7 | `features/safety/monitoring_rules_spec.rb` | `jobs/better_together/content_monitoring_scan_job_spec.rb`<br>`requests/better_together/content_monitoring_callbacks_spec.rb` |
| AC-S8 | `features/safety/monitoring_providers_spec.rb` | `jobs/better_together/content_monitoring_scan_job_spec.rb`<br>`requests/better_together/content_monitoring_callbacks_spec.rb` |
| AC-S9 | `features/safety/monitoring_providers_spec.rb` | `jobs/better_together/content_monitoring_scan_job_spec.rb`<br>`services/better_together/content_monitoring/consent_spec.rb` |
| AC-S10 | `features/safety/content_checks_consent_spec.rb` | `services/better_together/content_monitoring/consent_spec.rb` |
| AC-S11 | `features/safety/monitoring_providers_spec.rb` | `jobs/better_together/content_monitoring_scan_job_spec.rb` |
| AC-S12 | `features/safety/content_checks_consent_spec.rb` | - |
| AC-X1 | `features/categories/category_colors_spec.rb`<br>`features/forum/topics_spec.rb`<br>`features/narrow_screens_spec.rb`<br>`features/notices/broadcasts_spec.rb`<br>`features/notices/narrow_screens_spec.rb` | - |
| AC-X2 | `features/forum/boundaries_spec.rb`<br>`features/notices/following_spec.rb`<br>`features/safety/held_content_spec.rb`<br>`features/safety/monitoring_rules_spec.rb` | `policies/better_together/follow_policy_spec.rb`<br>`policies/better_together/report_policy_monitoring_spec.rb`<br>`requests/better_together/api/v1/broadcasts_api_spec.rb` |
| AC-X3 | `features/forum/boundaries_spec.rb`<br>`features/notices/broadcast_safeguards_spec.rb`<br>`features/notices/broadcasts_spec.rb` | `models/better_together/follow_spec.rb`<br>`policies/better_together/broadcast_policy_spec.rb`<br>`requests/better_together/api/v1/broadcasts_api_spec.rb`<br>`services/better_together/seeds/platform_export_broadcasts_spec.rb` |
| AC-X4 | `features/portability_and_api_parity_spec.rb` | `services/better_together/seeds/platform_export_broadcasts_spec.rb`<br>`services/better_together/seeds/platform_export_monitoring_spec.rb` |
| AC-X5 | `features/portability_and_api_parity_spec.rb` | `requests/better_together/api/v1/broadcasts_api_spec.rb`<br>`requests/better_together/api/v1/categories_api_spec.rb`<br>`requests/better_together/api/v1/comments_api_spec.rb`<br>`requests/better_together/api/v1/follows_api_spec.rb`<br>`requests/better_together/api/v1/monitoring_rules_api_spec.rb`<br>`requests/better_together/api/v1/post_read_states_api_spec.rb` |

## Reuse

`ContentSecurity::RuleEngine`, `Report` and `Safety::Case`, `SafetyReportNotificationService`,
`manage_platform_safety`, `BetterTogether.register_adapter`, agreements, `PlatformRecord`, the seed registry.
