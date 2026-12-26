# Notices and following

Status: in progress on `feat/notices-and-following`. Work PRs: N1, N2, N3.

## Goal

Platforms and communities can tell members what is happening, and members can follow what they care about.
Important notices reach members by default. Every kind can be switched off.

## Decisions

- Platform managers send platform broadcasts. Community organizers send broadcasts to their own community.
- Any notice kind can be switched off. Outage notices cover planned work only.
- The existing per-person notification toggles are the opt-out. No second preference or list system is added.
- A follow is not a billing subscription, so the model is `Follow`.
- Platform managers see what they can see today. The web seed export holds only what the exporting manager can view.

## Stories and acceptance criteria

| Story | Id | Criterion |
|---|---|---|
| Member gets important notices without signing up | AC-N1 | A member who never opened settings gets in-app and email notices; later members get later ones |
| | AC-N2 | Pending, ended and other-platform people get nothing |
| Member can switch off any kind | AC-N3 | A toggle stops that kind only |
| | AC-N4 | Email off keeps in-app notices |
| | AC-N5 | The email link works without sign-in after a confirm; opening it alone changes nothing; altered or expired links are refused |
| | AC-N6 | Every notice email has unsubscribe headers, sender name and mailing address |
| Platform manager tells people what is happening | AC-N7 | Compose in several languages, preview, test to myself, see the recipient count, confirm |
| | AC-N8 | Nothing sends without confirm; a retry or double click sends no duplicate |
| | AC-N9 | Scheduling works and can be cancelled |
| | AC-N10 | Sending is refused without a mailing address |
| Community organizer announces to the community | AC-N11 | Reaches only that community; others are refused by screen, URL and API; plain members cannot compose |
| | AC-N12 | Sees counts only; each send is logged |
| Member follows what they care about | AC-N13 | Following a category in a community notifies of new posts there only |
| | AC-N14 | Watching a topic notifies of replies; posting or replying watches it; stopping stays stopped |
| | AC-N15 | One community's announcements can be muted |
| | AC-N16 | Never about what the member cannot see, blocked people or their own action; one notice per event |
| | AC-N17 | Deleting the account removes follows |
| Anyone can report harm | AC-S1 | A recipient can report a broadcast |
| Everyone | AC-X1 | Every new or changed view works at 360 px and by keyboard, passes axe, in `en`, `es`, `fr`, `uk` |
| | AC-X2 | Every denial is proven by policy probe, API spec and a browser attempt |
| Operator | AC-X3 | No new or changed record crosses platforms |
| | AC-X4 | Web export holds only what the manager can view; the full export holds everything; both plant cleanly, silently and repeatably |
| Integrator | AC-X5 | Each API resource enforces the same rules as the screens |

## Coverage rule

Each criterion has a model, request, policy or job spec **and** an end-to-end browser spec under
`spec/features/notices/`, with the id in the example description. Mail criteria read the captured email
and follow its link. Nothing closes on a skipped or pending spec.

| Id | Browser specs | Other specs |
|---|---|---|
| AC-N1 | `features/notices/notice_preferences_spec.rb` | - |
| AC-N2 | `features/notices/notice_preferences_spec.rb` | `jobs/better_together/broadcast_delivery_job_spec.rb` |
| AC-N3 | `features/notices/notice_preferences_spec.rb` | `jobs/better_together/broadcast_delivery_job_spec.rb` |
| AC-N4 | `features/notices/notice_preferences_spec.rb` | - |
| AC-N5 | `features/notices/notice_preferences_spec.rb` | `requests/better_together/notice_unsubscribes_spec.rb` |
| AC-N6 | `features/notices/notice_preferences_spec.rb` | - |
| AC-N7 | `features/notices/broadcasts_spec.rb` | - |
| AC-N8 | `features/notices/broadcast_safeguards_spec.rb`<br>`features/notices/broadcasts_spec.rb` | `jobs/better_together/broadcast_delivery_job_spec.rb` |
| AC-N9 | `features/notices/broadcasts_spec.rb` | `requests/better_together/api/v1/broadcasts_api_spec.rb` |
| AC-N10 | `features/notices/broadcasts_spec.rb` | - |
| AC-N11 | `features/notices/broadcast_safeguards_spec.rb`<br>`features/notices/broadcasts_spec.rb` | `policies/better_together/broadcast_policy_spec.rb`<br>`requests/better_together/api/v1/broadcasts_api_spec.rb` |
| AC-N12 | `features/notices/broadcasts_spec.rb` | `requests/better_together/api/v1/broadcasts_api_spec.rb` |
| AC-N13 | `features/notices/following_spec.rb` | - |
| AC-N14 | `features/notices/following_spec.rb` | - |
| AC-N15 | `features/notices/following_spec.rb` | - |
| AC-N16 | `features/notices/following_spec.rb` | - |
| AC-N17 | `features/notices/following_spec.rb` | - |
| AC-S1 | `features/forum/rich_replies_spec.rb`<br>`features/notices/broadcasts_spec.rb` | - |
| AC-X1 | `features/categories/category_colors_spec.rb`<br>`features/forum/topics_spec.rb`<br>`features/notices/broadcasts_spec.rb`<br>`features/notices/narrow_screens_spec.rb` | - |
| AC-X2 | `features/forum/boundaries_spec.rb`<br>`features/notices/following_spec.rb` | `policies/better_together/follow_policy_spec.rb`<br>`requests/better_together/api/v1/broadcasts_api_spec.rb` |
| AC-X3 | `features/forum/boundaries_spec.rb`<br>`features/notices/broadcast_safeguards_spec.rb`<br>`features/notices/broadcasts_spec.rb` | `models/better_together/follow_spec.rb`<br>`policies/better_together/broadcast_policy_spec.rb`<br>`requests/better_together/api/v1/broadcasts_api_spec.rb`<br>`services/better_together/seeds/platform_export_broadcasts_spec.rb` |
| AC-X4 | `features/portability_and_api_parity_spec.rb` | `services/better_together/seeds/platform_export_broadcasts_spec.rb` |
| AC-X5 | `features/portability_and_api_parity_spec.rb` | `requests/better_together/api/v1/broadcasts_api_spec.rb`<br>`requests/better_together/api/v1/categories_api_spec.rb`<br>`requests/better_together/api/v1/comments_api_spec.rb`<br>`requests/better_together/api/v1/follows_api_spec.rb`<br>`requests/better_together/api/v1/post_read_states_api_spec.rb` |

## Design

- `notification_preferences` gains `notify_on_outages`, `notify_on_security`, `notify_on_platform_updates`,
  `notify_on_community_announcements` and `notify_on_followed`, all default on. A kind toggle stops email
  and in-app; `notify_by_email` still stops all email.
- Unsubscribe links are signed, bound to one person, platform and toggle, and need a confirm step.
- `Broadcast`: kind, sender, translated subject and body, audience, schedule, status. One Noticed event per send.
- `Follow`: person, followable (post, category, community), community scope, following or muted.
- Follow notices are triggered from model commit callbacks.

## Reuse

`Person#notification_preferences`, `shared/fields/toggle_switch`, `people/_preferences*`, `SettingsController`,
`PersonDeletionAnonymizer`, `ApplicationNotifier`, the `CommentAddedNotifier` preference check, the mailer
layout, `PlatformRecord`, `PlatformRecordPolicy`, the `Commentable` extension pattern, `Creatable`,
`Translatable`, `PerUserThrottling`, `Reportable`, `Seeds::Registry`, `Api::ApplicationResource`.

## Model audit

| Model | Platform scope | Seed type | API | Policy |
|---|---|---|---|---|
| `Broadcast` (new) | `PlatformRecord` | `broadcast`, never resent after planting | `broadcasts` | `BroadcastPolicy` |
| `Follow` (new) | `PlatformRecord` | `follow`, full export only | `follows`, own records | `FollowPolicy` |
| `Person` (changed) | preference applies per platform account | preferences in `person`, full export only | `people` | existing |
| Noticed rows | confirm platform stamping | not exported | existing `notifications` | existing |

People planted without preference data start with notice toggles off.

## Access contracts

`broadcasts.yml` and `following.yml` are new; `people.yml` is updated for toggles and unsubscribe links.

## Diagrams

- [Broadcast send](../../diagrams/source/notices_broadcast_send_flow.mmd)
- [Delivering a notice](../../diagrams/source/notices_delivery_flow.mmd)
- [Unsubscribe](../../diagrams/source/notices_unsubscribe_flow.mmd)
- [Follow and notify](../../diagrams/source/notices_follow_notify_flow.mmd)
- [Models and associations](../../diagrams/source/notices_following_models_erd.mmd)

## Out of scope

Mentions, email digests, alerts that work while the platform is down, bounce handling, sending across
separate applications.
