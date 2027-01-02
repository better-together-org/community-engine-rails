# Members choose community or public profile visibility

## Context

Community Engine (CE) members cannot set who sees their profile. The 19 October readiness assessment
(`docs/assessments/person_profile_self_serve_privacy_assessment_2026-10.md`) set seven criteria and said "not ready".
This plan designs and builds all seven, in two releases behind two flags that stay off:

- **Release A:** members can choose `private` or `community` (criteria 1, 2, 3, 6, plus three fixes).
- **Release B:** members can also choose `public`, with anonymous-by-default identity (criteria 4, 5, 7).

Code was read at `main` `f3a7fcf8e`.

## Decisions already made

| Question | Decision |
|---|---|
| What "community" means | Any signed-in person with an active membership on this platform |
| Order | `community` first, `public` after pseudonyms and identity choice |
| Publication and other credits | Named unless the person opts out |
| Who sees pseudonyms | Signed-out visitors and federation. Members keep seeing names |
| Conversation partners of a private person | Name and picture only, no profile page or directory entry |
| Run scope | A and B in one run, both flags off |

## Access rules

"Member" means an active platform membership. A pending or non-member account is treated as signed out.
Blocks still hide the profile both ways. The platform privacy ceiling always applies.

| Profile setting | Signed out sees | Member sees |
|---|---|---|
| public | page, name, photo | the same |
| community | no page; on content: pseudonym, or name if `named` | page, directory entry, name, photo |
| private | no page; on content: pseudonym, or name if `named` | no page; name on content; generated avatar |

- **Conversation partner** of a private person: name and photo, nothing else.
- **Credits** (publication authors, editors, photographers): named to everyone unless the person opts out. The photo
  shows only for public or `named` profiles. Opting out shows the pseudonym to signed-out visitors.
- **Changing visibility:** only the person may make their profile more open. An administrator or API client with
  `update_person` may only make it more private. Standing roles gain no new read access.
- **Unclaimed profiles** (no confirmed account, such as imported authors or officials): unchanged, named, operator
  managed, exempt from the agreement.
- **Mirrored and remote people:** unchanged; the origin decides.
- **Federation:** follows the signed-out column.

## Stories and acceptance criteria

Each criterion gets a model, request, policy or job spec **and** a Capybara spec naming its id.

**Release A**

| Story | Criteria |
|---|---|
| **Member:** I choose who can see my profile | AC-V1 Settings and the profile form offer the levels available to me, with the current one shown. AC-V2 before saving I see a plain-language preview of what each audience sees. AC-V3 opening up needs my acceptance of the profile agreement; without it nothing changes. AC-V4 one click returns me to private, from the same screen, with no agreement step. AC-V5 errors are clear and lose nothing |
| **Member:** nothing changes without me | AC-V6 upgrade and enabling a flag change no one's setting. AC-V7 no one else can make my profile more open by screen, API, MCP or crafted request. AC-V8 with the flag off there is no control and a crafted request is refused |
| **Community member:** I can find people who chose to be found | AC-V9 members see `community` profiles in the directory, pickers and on content; signed-out and pending accounts do not |
| **Person in a conversation** | AC-V10 I still see who I am talking to and can reply; I cannot open a private profile |
| **Platform steward:** I control rollout | AC-V11 the flag is per platform and off by default; staff can lower a member's visibility |
| **Everyone** | AC-V12 every new or changed view passes axe (WCAG 2.0/2.1 A, AA) in en, es, fr, uk, desktop and mobile |

**Release B**

| Story | Criteria |
|---|---|
| **Member:** I can be public | AC-V13 `public` is offered when its flag is on, warns when the platform ceiling hides it, and my personal community follows without listing itself anywhere new |
| **Member:** I decide if my name is public | AC-V14 `anonymous` (default) or `named`, separate from visibility. AC-V15 a stable pseudonym and generated avatar, not reversible, with no name, handle, slug or link leaking through text, alt, aria, titles or meta tags |
| **Contributor** | AC-V16 credits are named unless I opt out |
| **Signed-out reader** | AC-V17 the same rule on bylines, comments, event hosts, offers and requests, member lists, mentions and publications |
| **Integrator or remote platform** | AC-V18 anonymous API, MCP, federation export and calendar files apply the same rule |
| **Member:** taking it back works | AC-V19 reverting takes effect on the next request, including cached pages and images; the preview says federated copies update at the next sync |
| **Everyone** | AC-V20 drafts on a profile show only to those who may edit them; contact details keep their own setting; signed-out visitors get no people directory |

### Draft member-facing wording

- **Private:** "Only you can open your profile. People you message see your name and picture."
- **Community:** "Signed-in members of this platform can open your profile and find you."
- **Public:** "Anyone on the web can open your profile."
- **Note on both A and B:** "Your name already appears to other members on things you post."
- **Agreement summary:** "Opening your profile shows your name, picture, description and the activity listed on your
  profile to the audience you choose. You can return to private at any time. Copies others have already saved or
  shared cannot be recalled."

## Design

### Reuse

| Existing | Use |
|---|---|
| `Privacy`, `PrivacyCeilingValidatable`, `privacy_ceiling_notice`, `privacy_badge` | levels, ceiling, badge and warning |
| `ApplicationPolicy#effective_public_query` / `effective_community_query` | replace the raw-column queries in `PersonPolicy::Scope` |
| `Agreement` / `AgreementParticipant` | versioned, audited consent |
| `BaselinePlatformMembership`, platform memberships | the definition of member |
| `FeatureGate`, `config/feature_gates.yml`, platform rollout form | two gates: `profile_visibility`, `public_profiles` |
| `people/_mention`, `profile_image_tag`, `mention_profile_path`, `MentionPrefetch` | single rendering path |
| Settings `#privacy` tab (commented out, "coming soon") and `SettingsController` | the screen |
| `config/access_contracts/people.yml`, probe, drift spec | the contract |

### New pieces

1. **`ProfileVisibility::Change`** service: the only way to change a claimed person's privacy. Checks gate, actor,
   direction and consent, syncs the personal community, records who and when. `privacy` is removed from the generic
   permitted params in `PeopleController`, `PersonResource` and MCP.
2. **`PersonPolicy#show_identity?`** (name and photo) beside `show?` (page). Conversation partners move from the scope
   to `show_identity?`. The profile photo download follows `show_identity?`, the cover image follows `show?`.
3. **Person-specific publishing check:** raising a claimed person's level needs **that person's** acceptance of a new
   `profile_publishing_agreement`, whatever the actor, including none. It replaces the content publishing agreement
   for people. It must not become the first-publish agreement (`apply_default_consent_metadata` forces that for
   `publishing_consent`, so use a non-first-publish kind).
4. **`PersonIdentity` resolver** (B): given viewer, person and context, returns name, avatar and link. Pseudonym is an
   HMAC of platform secret and person id mapped to localized words. Every surface calls it.
5. **Guard spec** (B): fails when a view, serializer, mailer or tool reads a person's name or photo outside the
   resolver, apart from a reasoned allowlist. This is how "every touch point" stays true.
6. **Cache keys** that include viewer class and an identity stamp wherever a name is inside a cached fragment.

### Model audit

No new models. New columns on `better_together_people` (already platform-scoped): `identity_disclosure`
(`anonymous` default) and `anonymous_credits` (false). Guarded, idempotent migration made with `better_together:*`
generators. Both added to the `person` seed type, API private fields and the personal data export. Consent rows are
not exported; a planted person is unclaimed. Person is already reportable.

## Branch, PRs and merge order

`feat/profile-visibility` from fetched `github/main`, plan copied to
`docs/implementation/current_plans/profile_visibility_plan.md`, draft PR to `main`. If #2513 (publications) and
#2560 (profile tabs) are still open, merge their tips into the base and state that they merge first.

| Id | Delivers | Criteria |
|---|---|---|
| **P1** | Fixes, standalone to `main`: refuse self-service `privacy` changes; directory applies the ceiling; conversation partners get identity only | V7, V8, V10 |
| **P2** | `community` means platform member; `show_identity?`; contract rows and a pending-account persona | V9, V10 |
| **P3** | Agreement, consent check, `ProfileVisibility::Change`, `profile_visibility` gate, personal community sync | V3, V6, V7, V11 |
| **P4** | Settings privacy tab, profile form entry, preview, consent, revert | V1 to V5, V12 |
| **P5** | `public` level and `public_profiles` gate (selectable only when the gate is on) | V13 |
| **P6** | Columns, resolver, pseudonym, avatar, web views, credit opt-out | V14 to V17 |
| **P7** | API, MCP, federation, calendar files, meta tags, cache keys, guard spec | V15, V18 |
| **P8** | Revert completeness, draft rules, `noindex` for non-public, operator report task and rollout guide | V19, V20 |

Each work PR ships specs, access contract rows, diagrams and screenshots with its code, and is reviewed before it is merged into the base branch.

## Access contract (same PR as the code)

`config/access_contracts/people.yml`: new rules `platform_member` (replaces `shared_community`),
`conversation_identity`, `owner_opens`, `staff_lowers`; new actions `show_identity` and `change_visibility`; a
pending-account persona in `personas.yml`. Probe updated in `spec/support/access_contract/resources.rb`, then
snapshot, generated docs and decision-tree diagrams regenerated. The resolver, MCP, federation and caches are not
covered by the Pundit probe, so each gets its own refusal spec and is listed as such in the PR.

## Documentation, diagrams and screenshots

| PR | Diagrams (Mermaid, `docs/diagrams/source`, rendered) | Views (desktop and mobile, annotated and plain, before and after) |
|---|---|---|
| P1, P2 | flow: who can see a profile, including refusals | profile show, directory, conversation header as each viewer |
| P3, P4 | process: member opens up and reverts; model: person, consent, community | settings tab (private, community, ceiling warning, agreement, errors, confirmations), profile form |
| P5 | flow: ceiling and community sync | public option, signed-out profile |
| P6 | flow: identity resolution; process: credit opt-out; model: new columns | byline, comment, event host, offer, request, member list, publication credits, identity settings |
| P7, P8 | flow: federation and API identity; process: operator rollout | any changed view, operator-facing output |

Also: a system doc under `docs/developers/systems/`, an end-user guide, a steward rollout guide, DOM contract specs,
Swagger for API changes, changelog, and the assessment updated with a criterion-to-spec table. The base PR carries the
view-to-screenshot and workflow-to-diagram matrix. A gap blocks the merge.

## Defaults chosen

- No per-field visibility in this work; contact details already have their own.
- No push retraction to federated mirrors; they update on the next sync. Recorded as a limit.
- Names typed by others into free text are not rewritten; only structured mentions, bylines and credits are.
- Invitation emails keep naming the inviter, since sending one is their own action.
- Existing `community` and `public` settings are left as they are. Widening `community` to all members affects
  almost no one, because registration already joins the host community.

## Finishing and verification

1. Base PR ready against `main` with coverage table (criterion to spec), model audit, diagrams, screenshots and merge
   order; targeted specs rerun on the final base; CI green.
2. A browser walk on a two-platform install at 1440 and 360 px as: owner, member, pending account, signed out,
   conversation partner, blocked person, steward. Both flags off first (nothing changed), then A, then B.
3. Revert test: open a profile, load cached pages, revert, confirm no name, photo or link remains for signed-out.

**Rollout:** merge, deploy with flags off, run the operator report (counts by privacy level),
enable A on staging, then per platform; enable B only after you have seen it on staging.
