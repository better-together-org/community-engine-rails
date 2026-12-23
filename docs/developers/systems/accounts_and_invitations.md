# Accounts, Invitations, and Agreements

This guide explains user account flows (Devise), platform invitations, required agreements, and how `User` relates to `Person`.

## Core Concepts

- `BetterTogether::User`: Devise-authenticated account (email/password, confirmable, recoverable, rememberable, JWT).
- `BetterTogether::Person`: Profile/identity used across the app (creator of content, recipient of notifications, memberships, etc.).
- Identification link: A join (`BetterTogether::Identification`) connects `User` (agent) to `Person` (identity):
  - `User has_one :person_identification` (active), `has_one :person, through: :person_identification`.
  - `Person has_one :user_identification`, `has_one :user, through: :user_identification`.

## Required Agreements at Sign-up

- Agreements (seeded via `AgreementBuilder`): `privacy_policy`, `terms_of_service`, optionally `code_of_conduct`.
- On the Devise sign-up page:
  - Required checkboxes shown if agreements exist.
  - `Users::RegistrationsController` blocks submission unless required agreements are checked.
  - After successful sign-up, `AgreementParticipant` records are created for the new `Person` for each required agreement (with `accepted_at`).

## Registration (Public vs Private Platform)

- Public: user completes sign-up and is signed in; confirmation email is sent (Devise confirmable).
- Private platform:
  - After sign-up (inactive), redirects to sign-in page; confirmation required before access.
- In both cases:
  - A `Person` is created via nested params/build helper.
  - Memberships are created:
    - Adds the person to the host community with role `community_member` (or role from an invitation, see below).
    - Adds the person to the platform their account belongs to with the platform's own `platform_member` role (the baseline membership, `BaselinePlatformMembership`). It is `pending` until the email address is confirmed, which activates it.

## Invitations Flow

- Platform managers can create `PlatformInvitation` records for a platform.
  - Validations: locale required, unique email per platform; throttling on inviter; status transitions pending→accepted.
  - After create: an invitation email is queued with a unique token URL.
- Accepting an invitation:
  - A user visiting the invitation URL lands on the Devise sign-up form with email prefilled.
  - On successful sign-up and confirmation of agreements:
    - Person is added to the host community with the invitation’s `community_role`.
    - If present, person is added to the host platform with the invitation’s `platform_role`.
    - The invitation is marked accepted, linking the `invitee` to the new `Person`.

## Invitation-Required Registration (Default)

- Platforms can be configured to require a valid invitation code to register (`Platform#requires_invitation`).
- When enabled (default for this project’s configuration), users cannot create accounts unless they supply a valid invitation code.
- Behavior in UI and controllers:
  - The registration page will display an invitation-required panel and a field to enter an invitation code when none is present.
  - The `invitation_code` persisted in the session (captured by `ApplicationController`) is passed through to the Devise flow and used to prefill and validate access.
  - Invitation acceptance applies roles to community/platform on successful registration.

## Passwords and Sessions (Devise)

- Sign-in/out: handled by Devise sessions controller.
- Confirmations: Devise confirmable module sends confirmation email on registration. Confirming proves the address only: it activates the baseline `platform_member` row and community memberships that need no approval. Memberships waiting on a steward (elevated platform roles, community join requests) stay pending.
- Password reset: Devise passwords controller handles reset requests and emails.

## Relationship: Users and People

- A `User` represents credentials and login state; a `Person` represents the human identity used across the system.
- Most domain actions (offers/requests/messages/etc.) are authored by `Person`, not `User`.
- Authorization & permissions are evaluated on `Person` memberships and roles.
- Notifications are addressed to `Person` (recipient in Noticed).
- A `User` delegates permission checks to its `Person` (`user.permitted_to?`).

## Post-registration Side Effects

- Community membership: new `Person` is added to the host community (role from invitation or default `community_member`).
- Platform membership: every account gets the baseline `platform_member` row on its own platform, at sign-up and on OAuth sign-in. A platform invitation that names a role adds that role as a separate row; roles stack. The baseline is free, read-only and never billed; paid or elevated roles are separate rows. Accounts created before this existed were given the row by `BackfillBaselinePlatformMemberships`.
- Agreements: `AgreementParticipant` rows created.

## Diagram

See the Mermaid diagram in `accounts_flow.mmd` for the end-to-end flows.

## Membership lifecycle (MBR-3)

Platform and community memberships share `BetterTogether::MembershipLifecycle`.

- Statuses: `pending`, `active`, `suspended`, `ended`. A membership is current only when active and inside `starts_at`..`ends_at`; `.active` and `current?` honour the dates.
- `end!(reason:)`, `suspend!(reason:)` and `reinstate!` keep the row as history. Ending stamps `ends_at`; the unique key (joinable, member, role) ignores ended rows so the role can be granted again.
- `source` records where a membership came from (direct, registration, invitation, request, trusted_domain, entitlement, wizard, backfill).
- Every create, activation, suspension, reinstatement, end, role change and removal writes an append-only `BetterTogether::MembershipEvent` with the actor and reason. A person purge deletes that person's events with them.
- `end!` and `suspend!` refuse to remove the last current steward (or governance council member). Plain `destroy` is unchanged; the management UI (MBR-4) will use `end!`.
- Quiet changes: these methods send no notification. Existing role-change and removal notifications still fire on `update`/`destroy`.

![Membership lifecycle](../../diagrams/exports/png/membership_lifecycle_state.png)

Source: [membership_lifecycle_state.mmd](../../diagrams/source/membership_lifecycle_state.mmd)

## Managing memberships in the UI (MBR-4)

Platform and community member cards now show each membership's status (current, pending, suspended, ended), where it came from (`source`) and its since/until dates, using the shared `better_together/memberships/_lifecycle` partial.

| Action | Route | Who | Effect |
|---|---|---|---|
| End membership | `PATCH .../:id/end_membership` | stewards and community managers, not on themselves | status `ended`, `ends_at` now, optional reason; row kept |
| Suspend | `PATCH .../:id/suspend` | same | status `suspended`; row kept |
| Reinstate | `PATCH .../:id/reinstate` | same | status `active`, end date cleared |
| Leave | `DELETE /communities/:id/person_community_memberships/:id/leave` | the member | ends their own community membership with reason `left` |

- The last current steward cannot be ended or suspended; the flash shows the model's error.
- There is no platform self-leave: every account holds the baseline platform membership.
- Ended and suspended rows appear on the community page only for people who manage members; everyone else sees current members.
- `destroy` still hard-deletes and is unchanged.

Screenshots: `docs/screenshots/{desktop,mobile}/membership_lifecycle_current.png` and `membership_lifecycle_suspended.png`.

## Successive terms and upgrades

A person can hold the same role again in a later term. Terms of one role may not overlap, and the unique key is (joinable, member, role, starts_at) over rows that are not `ended`. A host that already had its own `starts_at` keeps its open-ended starts as they are. The creator backfill seeds the Organizer role first on installs that predate it.

Before any host app moves to a newer Community Engine version, migrate a local copy of its production database with that version. Empty-database and CI runs cannot show data collisions like these.
