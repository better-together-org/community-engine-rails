# Background communities

Some records need a community only as plumbing: it holds memberships, calendars, content and permissions, and people
reach it through the owner's own screens. A person's primary community is the first case. A host app's venue community
is another.

![Background community flow](../../diagrams/exports/png/background_community_flow.png)

Source: [`background_community_flow.mmd`](../../diagrams/source/background_community_flow.mmd)

## Declaring an owner

Include the concern in the model that owns the community. `Person` already does.

```ruby
class Venue < ApplicationRecord
  include BetterTogether::PrimaryCommunity
  include BetterTogether::BackgroundCommunityOwner

  has_community(class_name: 'VenueCommunity')
end
```

It is derived from the owner's `community_id`, so there is no column or backfill. A host community and a platform's
primary community are never background, even if a record points at them.

## What changes

- `Community.foreground` leaves background communities out. Use it in every list, picker and directory. Never use it
  in an access check: `CommunityPolicy::Scope` still returns everything the viewer may see.
- `community.background?` answers for one record.
- `CommunityPolicy` refuses `update`, `destroy`, `manage_roles` and `view_members`. Suspend, quarantine and hide stay.
- Community memberships cannot be created, changed or reinstated through the community, and nobody can be invited,
  request to join or join. Removing access stays possible.
- The community page still opens for anyone who could see it before. It has no management controls.

## Surfaces

| Surface | Background communities |
|---|---|
| Communities index and its map, settlement pages, sitemap | left out |
| Profile Communities tab | left out |
| Search results, communities block, block community pickers, event host picker, quota grant picker | left out |
| `GET /api/v1/communities` and a person's `communities` relationship | left out |
| MCP community list and public communities resource | left out |
| Host dashboard community cards and membership review | left out |
| `GET /api/v1/communities/:id`, membership records and their `joinable` | unchanged |
| Posts, events, pages and calendars belonging to the community | unchanged |

Other models that use `PrimaryCommunity` (buildings, floors, rooms, countries, states, regions, settlements) are not
background owners. Platforms never are.
