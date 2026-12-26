# Person profile self-serve privacy: readiness assessment (2026-10-19)

Assessed `main` at `929bb51a9`. Verdict: not ready for members to set their own profile privacy.
Profile privacy stays admin or API controlled until the criteria below are met.

## Part A: fixes to existing features (shipped for 0.11.0)

| Area | Change |
|------|--------|
| Contact details | Private contact items no longer render to other viewers |
| JSON:API | Email and preference attributes limited to the person and authorised admins |
| Messaging | Blocks stop new conversations and messages in both directions |
| Notifications | No comment, Joatu match or message notices across a block |
| Events | Visibility, RSVPs, attendee list and counts respect blocks |
| Invitations | Event, community and platform invitations refuse a blocked person, including by email |
| Abuse | Per-user throttles, tunable by environment variable |
| Docs | Profile visibility described as admin or API controlled |

## Part B: criteria before enabling self-serve publication

1. `public` is reachable: the privacy ceiling and personal-community sync are fixed and specced.
2. A profile-specific publishing agreement exists, and the blank `Current.agent` bypass in `PublicVisibilityGate` is closed for people.
3. Privacy picker in the profile form and Settings, with a plain-language preview, consent, one-click revert, and cache, sitemap and search purge on revert.
4. Private profiles on public content show a stable per-person pseudonym and generated avatar.
5. Separate opt-in `identity_disclosure` (`anonymous` default, `named`), applied through one central resolver at every touch point: mentions, bylines, event organizers, Joatu, search, conversation participants, notifications, emails, JSON:API, MCP and federated attribution.
6. Feature flag, off by default; staging first, then host apps.
7. Revisit per-field visibility, draft-event visibility, People listing public people only, and federated mirror retraction.

## Deferred

Mute (one-way, silent, private to the muter) is not defined or built; revisit after launch.

## Status (2026-12-26): built, both gates off by default

The criteria above are built on `feat/profile-visibility`. Members can change nothing until an operator turns a
gate on: `profile_visibility` (private or community), then `public_profiles`
(see the [rollout guide](../platform_organizers/profile_visibility_rollout.md)). The verdict stands for any
platform that has not been through that guide on staging.

| Part B | State |
|--------|-------|
| 1 Public reachable | Done |
| 2 Publishing agreement, no bypass | Done |
| 3 Picker, preview, consent, revert | Done. Profiles are not in the sitemap or search index, so there is nothing to purge there |
| 4 Pseudonym and generated avatar | Done, for signed-out visitors and federation; members keep seeing names |
| 5 `identity_disclosure` and one resolver | Done for web, JSON:API, MCP, federation and calendar files |
| 6 Feature gates, off by default | Done |
| 7 Revisit | Drafts and the people directory are done. Per-field visibility and retraction from federated mirrors are not built |

### Acceptance criteria and specs

Paths are under `spec/`; `better_together/` and `_spec.rb` are left off.

| Id | Criterion | Specs |
|----|-----------|-------|
| V1 | Current level and choices in settings and profile form | `requests/settings_profile_visibility`, `features/profile_visibility_settings` |
| V2 | Plain-language preview before saving | `requests/settings_profile_visibility`, `features/profile_visibility_settings` |
| V3 | Opening up needs the agreement | `services/profile_visibility/change`, `features/profile_visibility_settings` |
| V4 | One click back to private | `requests/settings_profile_visibility`, `features/profile_visibility_settings` |
| V5 | Clear errors, nothing lost | `requests/settings_profile_visibility`, `features/profile_visibility_settings` |
| V6 | Nothing changes by itself | `services/person_identity`, `features/profile_choice_limits` |
| V7 | No one else can open a profile | `requests/person_self_privacy`, `services/profile_visibility/change`, `features/profile_choice_limits` |
| V8 | Gate off: no control, requests refused | `requests/settings_profile_visibility`, `features/person_identity_in_conversations` |
| V9 | Members find community profiles | `policies/person_identity_policy`, `features/community_profile_visibility` |
| V10 | Conversation partners get name and picture only | `requests/api/v1/conversation_partner_identity_api`, `features/person_identity_in_conversations` |
| V11 | Per-platform gate, staff may lower | `services/profile_visibility/change`, `requests/person_identity_revert`, `features/profile_choice_limits` |
| V12 | Accessibility | `features/profile_visibility_settings`, `features/profile_identity` |
| V13 | Public level, with ceiling warning | `services/profile_visibility/change`, `features/profile_visibility_settings` |
| V14 | Anonymous by default, or named | `services/person_identity`, `features/profile_identity` |
| V15 | Stable pseudonym, no name leaks | `guards/person_identity_guard`, `features/profile_identity` |
| V16 | Credits named unless opted out | `requests/person_identity_surfaces`, `features/profile_choice_limits` |
| V17 | Same rule on every web surface | `requests/person_identity_surfaces`, `features/profile_identity` |
| V18 | Same rule for API, MCP, federation, calendar files | `requests/person_identity_machine_surfaces`, `guards/person_identity_guard` (no screen, so no browser spec) |
| V19 | Reverting applies on the next request | `requests/person_identity_revert`, `features/profile_visibility_settings` |
| V20 | Drafts, contact details, no signed-out directory | `requests/person_identity_revert`, `features/profile_choice_limits` |
