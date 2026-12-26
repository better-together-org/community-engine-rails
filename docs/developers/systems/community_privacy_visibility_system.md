# Better Together Community Privacy Visibility System

## Overview

PR `#1150` extends the shared `BetterTogether::Privacy` concern with a third visibility level: `community`.

The goal of this privacy level is to support content that should not be world-readable, but also should not be restricted only to creators, managers, or explicitly invited/private viewers. In the corrected implementation, `community` means:

- **guests** only see `public`
- **community members** can see `community` records only when the record resolves to a community they belong to
- **signed-in non-members** do not get blanket `community` visibility
- **creators, managers, members, hosts, and invitees** keep their existing additive access paths for `private` and special cases

This PR completes the minimum coherent rollout for that contract across the shared privacy concern, primary policy scopes, UI selectors, and reviewer evidence.

## Behavior Contract

| Audience | `public` | `community` | `private` |
| --- | --- | --- | --- |
| Guest | Yes | No | No |
| Signed-in non-member | Yes | No | No |
| Member of the scoped community | Yes | Yes, when the record resolves to that community | No |
| Creator / author | Yes | Yes | Yes, for owned records where policy already grants it |
| Platform / community manager | Yes | Yes | Yes |
| Invite / host / other special cases | Existing policy-specific rules still apply | Existing policy-specific rules still apply | Existing policy-specific rules still apply |

### People are the exception

A `community` **profile** is visible to every member of the platform, not only to members of a shared community (`PersonPolicy` with `PlatformMembers`). A member has an extra platform role, or a current membership in one of the platform's communities or the baseline platform membership. Where joining needs approval, only the primary community (or a granted role) admits. A suspended, removed or unconfirmed person, and on an approval-gated platform a person whose join request is still waiting, is not a member: they see no community profiles and theirs is listed to no one. Co-members of a shared community stay visible to members, which keeps unclaimed profiles as they were. Blocks and the platform privacy ceiling still apply.

### Opening a profile

Only the person may make their claimed profile more open, and only after accepting the Profile Publishing Agreement. `Person` enforces this for every write path; `ProfileVisibility::Change` is the member-facing service and also checks the `profile_visibility` gate (off by default). Staff can lower visibility. The personal community is lowered with the profile and never raised, because raising it would list it in the communities directory. Unclaimed profiles keep the content publishing agreement rule.

![Profile visibility change flow](../../diagrams/exports/png/profile_visibility_change_flow.png)

Members use **Settings → Privacy** (`PATCH settings/profile_visibility`); the profile form shows the current level and links there. With the gate off there is no control, except the way back to private for someone who accepted the agreement. See the [member guide](../../end_users/profile_visibility.md).

`public` is a choice only when the `public_profiles` gate is also on. The platform privacy ceiling still applies and the settings screen says so. The personal community does not cap its person and is not raised.

![Public profiles and the platform ceiling](../../diagrams/exports/png/profile_visibility_public_ceiling_flow.png)

![Profile visibility and consent records](../../diagrams/exports/png/profile_visibility_consent_model.png)

### How people are named

`PersonIdentity` is the one answer to "what may this viewer see of this person". It does nothing until `public_profiles` is on. Views use `person_identity` / `identity_name`, `people/mention` and `profile_image_tag`, which go through it. Members see names; others see a stable pseudonym unless the person is public, chose to be named (`identity_disclosure`), or is credited without opting out (`anonymous_credits`). Only the person may choose to be named (`ProfileVisibility::IdentityChange`; `Person` enforces it). Fragment cache keys carry the audience while protection is on. Live comments are broadcast twice, on a members-only stream and a general one. A change to anyone's name or visibility expires cached fragments. 

![Identity resolution](../../diagrams/exports/png/profile_identity_resolution_flow.png)

![Identity choice records](../../diagrams/exports/png/profile_identity_choice_model.png)

#### Software and files

- API: `PersonIdentityMasking` masks name, slug, identifier, handle and pictures on a person the viewer reaches but cannot open.
- MCP tools name people through `ApplicationTool#person_name`.
- Calendar JSON names people through `PersonIdentity` and gives an email address only to its owner. ICS files carry no person data. Feed validators change when a name or visibility changes.
- Federation content exports carry no person names.
- `spec/guards/person_identity_guard_spec.rb` fails on a new direct read of a person. Route it through the resolver, or list it with a reason in `person_identity_allowlist.yml`.

![Identity on machine surfaces](../../diagrams/exports/png/profile_identity_machine_surfaces.png)

## Core Implementation

### Shared concern

- `app/models/concerns/better_together/privacy.rb`
  - adds `community` to `PRIVACY_LEVELS`
  - adds `privacy_community`
  - preserves translated enum support through `translate_enum :privacy`

### Shared policy helpers

- `app/policies/better_together/application_policy.rb`
  - resolves the record's scoped community through direct `community`, `primary_community`, `platform`, or `interestable` associations
  - allows `community` visibility only for members of that resolved community
  - keeps `private` gated behind existing management, ownership, membership, or invitation paths

### Updated user-facing policy surfaces

This PR extends membership-gated community visibility on the primary content and community browsing paths:

- `PagePolicy`
- `PostPolicy`
- `ChecklistPolicy`
- `ChecklistItemPolicy`
- `CommunityPolicy`
- `EventPolicy`
- `CallForInterestPolicy`
- `CalendarPolicy`
- `PlatformPolicy`

`PersonPolicy` already had richer community-aware logic and remains the most specialized privacy scope in this area.

## Authoring UI

The privacy level has to be a real authoring option, not just a stored enum value.

This PR ensures the checklist edit form uses the shared `privacy_field` helper so it stays aligned with the current enum list. The checklist item form already used the shared helper; its updated help text now matches the actual available visibility model.

## Reviewer Evidence

### Diagrams

- Source: `docs/diagrams/source/community_privacy_visibility_flow.mmd`
- Source: `docs/diagrams/source/community_privacy_policy_surfaces.mmd`
- Rendered exports:
  - `docs/diagrams/exports/png/community_privacy_visibility_flow.png`
  - `docs/diagrams/exports/svg/community_privacy_visibility_flow.svg`
  - `docs/diagrams/exports/png/community_privacy_policy_surfaces.png`
  - `docs/diagrams/exports/svg/community_privacy_policy_surfaces.svg`

### Screenshots

- `docs/screenshots/desktop/community_privacy_checklist_form.png`
- `docs/screenshots/mobile/community_privacy_checklist_form.png`
- `docs/screenshots/desktop/community_privacy_badge.png`
- `docs/screenshots/mobile/community_privacy_badge.png`

These screenshots are generated from `spec/docs_screenshots/better_together/community_privacy_review_spec.rb`.

## Spec Coverage

This PR adds targeted evidence instead of relying only on a broad concern spec:

- `spec/models/better_together/concerns/privacy_spec.rb`
- `spec/policies/better_together/page_policy_spec.rb`
- `spec/policies/better_together/post_policy_spec.rb`
- `spec/policies/better_together/checklist_policy_spec.rb`
- `spec/policies/better_together/checklist_item_policy_spec.rb`
- `spec/policies/better_together/community_policy_spec.rb`
- `spec/policies/better_together/call_for_interest_policy_spec.rb`
- `spec/policies/better_together/event_policy_spec.rb`
- `spec/policies/better_together/platform_policy_spec.rb`
- `spec/requests/better_together/checklists_spec.rb`

The key assertions now prove that:

- guests cannot see community-scoped records on the covered surfaces
- signed-in non-members do not automatically gain community-scoped access
- members of the resolved community can see community-scoped records where the model can resolve that scope
- creator / manager / invitation rules still work as before
- the checklist edit form actually renders the `community` option

## Accessibility And Help Text

- Privacy remains exposed through the shared select control used elsewhere in Better Together.
- The checklist item help text now accurately describes the available visibility choices.
- Screenshot evidence captures both authoring and rendered-display states so reviewers can confirm the help text and badge language visually.

## Community Chip On Posts

Post cards, list items, table rows and the post show page identify the owning community with `community_chip(post.community)` (`CommunitiesHelper`, partial `better_together/shared/_community_chip`).

- The chip is a bordered pill with the community image, the name, a trailing community icon, a visually hidden "Community:" label for screen readers and a tooltip ("Posted in the ... community"), so it is not mistaken for a contributor mention.
- The chip is omitted when the viewer cannot `show?` the community, so a visible post never reveals a hidden community.
- It is omitted on the index when the page is already scoped to that community (`community_id` param); the show page always renders it (`hide_current: false`).
- Visibility is memoized per request, and the posts index preloads `community` with its translations and profile image.
- The helper takes a community, not a post, so other community-scoped models can reuse it. Events and Joatu are tracked in the community scope assessment (issue 1933).

## Risks And Boundaries

- This PR intentionally completes the **primary browsing and authoring surfaces** first. Additional specialized privacy-heavy areas can reuse the same shared helpers and contract if they need follow-up.
- `community` is implemented as **membership in the resolved community**, not blanket signed-in visibility.
- Some privacy-bearing models still do not expose a resolvable platform/community scope. Those records do not silently broaden access under `community`; they continue to rely on creator/manager/special-case access until a real scoped-community association exists.
