# Governance mandates

A seat or an office on a governing body (a board, a committee) is an ordinary community membership. Its dates,
status and history come from the membership lifecycle. A `BetterTogether::GovernanceMandate` adds how it is held:
the kind of mandate, why it ended, how precisely the dates are known and whether the holder is listed publicly.

The body itself is a `BetterTogether::GoverningBody`, a community subtype that can name the community it governs.
Every platform gets default office roles for it (Director, President, Vice President, Secretary, Treasurer), which
carry no permissions and can be renamed or added to like other roles.

A mandate grants no permissions. A seat and an office are separate memberships, so an office can change while the
seat continues.

`BetterTogether::Governance::Roster` is the read path: `current`, `held_on`, `former` and `history`. Only memberships
with a mandate appear. Pass `listed_only: true` for anything public, and still apply the viewer's access to each
person's profile.

```mermaid
erDiagram
    COMMUNITY ||--o{ PERSON_COMMUNITY_MEMBERSHIP : "seats and offices"
    PERSON_COMMUNITY_MEMBERSHIP ||--o| GOVERNANCE_MANDATE : "rests on"
```

Diagram: [source](../diagrams/source/governance_mandates_schema_erd.mmd),
[PNG](../diagrams/exports/png/governance_mandates_schema_erd.png),
[SVG](../diagrams/exports/svg/governance_mandates_schema_erd.svg).

## Board tab

A governing body's page has a **Board** tab: current and past terms, vacant offices, and, for whoever keeps the
records, forms to record a term or end one. Only offices that carry no permissions can be recorded there. A term
entered with an end date in the past is stored as history and notifies nobody.

![Board tab](../screenshots/desktop/governance_board_roster.png)

## Meetings

A `BetterTogether::GovernanceMeeting` records a body's annual, special or board meeting on an event: the date notice
was sent, a head count against quorum, and agenda and minutes pages. No individual attendance is kept. Only the
records keepers see the list; a page's own publishing decides who reads minutes. A missed quorum is shown, not
enforced. A body has at most one meeting of each kind on a day. Agenda and minutes are pages; a file can be attached to a page.

Diagrams: [who does what](../diagrams/exports/png/governance_meetings_process.png),
[request flow](../diagrams/exports/png/governance_meetings_request_flow.png),
[model](../diagrams/exports/png/governance_meetings_model.png).

![Meetings](../screenshots/desktop/governance_board_meetings.png)

## Page blocks

Two content blocks build a board page from the records, so nobody retypes it:

- **Governance roster:** listed holders of one body, as cards or a list, optionally with past terms or as of a date.
- **Governance offices:** each office, what it is responsible for, and who holds it.

Both show listed holders only, to everyone, and only for a body the viewer may see. A photo and a profile link appear
only when the viewer may open that profile.

![Governance blocks](../screenshots/desktop/governance_blocks.png)

## Past boards

The Board tab lists the board as it stood after each past annual meeting, newest first, using the same terms the
viewer may already read. The meeting record stays private: only its date is used, and only when the viewer can open
the meeting's event. A year with a private event, or with no term to show, is left out.

