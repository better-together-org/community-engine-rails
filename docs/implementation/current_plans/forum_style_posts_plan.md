# Forum-style posts

Status: in progress on `feat/forum-posts`. Work PRs: F1 to F8.

## Goal

Members can browse, start and follow discussions in their community, using ordinary posts.

## Decisions

- The existing posts index gains a `topics` view. A discussion is a post; there is no second content type.
- Categories are shared within a community and show their colour.
- Replies gain rich text, reply-to, edit, remove, hide and lock. Posts gain pin.
- Web, email and API replies go through one authorized service for creating replies.
- Platform managers see what they can see today. The web seed export holds only what the exporting manager can view.

## Stories and acceptance criteria

| Story | Id | Criterion |
|---|---|---|
| Member browses discussions | AC-F1 | Each topic shows title, categories, posters, replies, last activity |
| | AC-F2 | Pinned first, then latest activity |
| | AC-F3 | Category filtering stays within the community |
| | AC-F4 | Counts and order never reveal replies the viewer may not see |
| | AC-F5 | Gate off means no topics view; signed-out visitors never get it |
| Member recognises categories | AC-F6 | A category's colour and name show on its chips everywhere, readably |
| Category editor sets colours | AC-F7 | Pick, type, preview, clear; bad values refused clearly |
| | AC-F8 | Only category editors can change it |
| Member starts a discussion | AC-F9 | The form arrives with category, community privacy and publish now; the topic appears at the top |
| Member replies richly and in context | AC-F10 | Formatting and images work; unsafe content is removed |
| | AC-F11 | Reply-to shows the reference and notifies once |
| | AC-F12 | Old plain comments look the same |
| | AC-F13 | Email and API replies are refused wherever the web form would refuse |
| Author corrects or withdraws words | AC-F14 | Edits are marked; removal leaves a placeholder and deletes content |
| Moderator keeps a thread healthy | AC-F15 | Hide and restore; hidden text reaches only moderators and the author |
| | AC-F16 | Lock stops replies; the author cannot lift it |
| | AC-F17 | Pin and unpin; others cannot |
| Returning member sees what changed | AC-F18 | New and unread markers, jump to first unread; private and removed with the account |
| Anyone can report harm | AC-S1 | Rich replies and topics can be reported |
| | AC-S2 | Editing or removing reported content keeps the reviewer's snapshot |
| Everyone | AC-X1 | Every new or changed view works at 360 px and by keyboard, passes axe, in `en`, `es`, `fr`, `uk` |
| | AC-X2 | Every denial is proven by policy probe, API spec and a browser attempt |
| Operator | AC-X3 | No new or changed record crosses platforms |
| | AC-X4 | Web export holds only what the manager can view; the full export holds everything; both plant cleanly, silently and repeatably |
| Integrator | AC-X5 | Each API resource enforces the same rules as the screens |

## Coverage rule

Each criterion has a model, request, policy or job spec **and** an end-to-end browser spec under
`spec/features/forum/`, with the id in the example description. Nothing closes on a skipped or pending
spec. The table of id to spec file is filled in by the PR that delivers the criterion.

## Delivered criteria

| Id | Browser specs | Other specs |
|---|---|---|
| AC-F1 | `features/forum/topics_spec.rb` | - |
| AC-F2 | `features/forum/topics_spec.rb` | `services/better_together/topic_listing_spec.rb` |
| AC-F3 | `features/forum/topics_spec.rb` | - |
| AC-F4 | `features/forum/topics_spec.rb` | `services/better_together/topic_listing_spec.rb` |
| AC-F5 | `features/forum/topics_spec.rb` | - |
| AC-F6 | `features/categories/category_colors_spec.rb` | - |
| AC-F7 | `features/categories/category_colors_spec.rb` | - |
| AC-F8 | `features/categories/category_colors_spec.rb` | `requests/better_together/api/v1/categories_api_spec.rb` |
| AC-F9 | `features/forum/topics_spec.rb` | - |
| AC-F10 | `features/forum/rich_replies_spec.rb` | - |
| AC-F11 | `features/forum/rich_replies_spec.rb` | - |
| AC-F12 | `features/forum/rich_replies_spec.rb` | - |
| AC-F13 | `features/forum/reply_sources_spec.rb` | `requests/better_together/api/v1/comments_api_spec.rb` |
| AC-F14 | `features/forum/moderation_spec.rb` | `policies/better_together/comment_moderation_policy_spec.rb` |
| AC-F15 | `features/forum/moderation_spec.rb` | - |
| AC-F16 | `features/forum/moderation_spec.rb` | - |
| AC-F17 | `features/forum/moderation_spec.rb` | `policies/better_together/comment_moderation_policy_spec.rb` |
| AC-F18 | `features/forum/unread_spec.rb` | `requests/better_together/api/v1/post_read_states_api_spec.rb` |
| AC-S1 | `features/forum/rich_replies_spec.rb` | - |
| AC-S2 | `features/forum/moderation_spec.rb` | `policies/better_together/comment_moderation_policy_spec.rb` |
| AC-X1 | `features/categories/category_colors_spec.rb`<br>`features/forum/topics_spec.rb` | - |
| AC-X2 | `features/forum/boundaries_spec.rb` | - |
| AC-X3 | `features/forum/boundaries_spec.rb` | - |
| AC-X4 | `features/portability_and_api_parity_spec.rb` | - |
| AC-X5 | `features/portability_and_api_parity_spec.rb` | `requests/better_together/api/v1/categories_api_spec.rb`<br>`requests/better_together/api/v1/comments_api_spec.rb`<br>`requests/better_together/api/v1/post_read_states_api_spec.rb` |

## Work order

| Id | Content |
|---|---|
| F1 | Access contract for current post and comment behaviour |
| F2 | Platform scope for comment settings, seed types for posts and replies, web and full export |
| F3 | One reply service, `comments` API |
| F4 | Category colours, `categories` API |
| F5 | Topics view, start a topic |
| F6 | Edit, remove, hide, lock, pin, evidence snapshot |
| F7 | Rich replies, reply-to |
| F8 | Unread and new markers |

## Reuse

`FramedIndex`, `PostsSearchFilter`, `_view_switcher`, `_agent_authors`, `people/_mention`, `CommentConfig`,
`CommentPolicy`, `Broadcastable`, `BlockFilterable`, `Reportable`, `ContentSecurity` upload scanning,
`Category#color_text`, `ColorContrast`, `categories_badge`, `PlatformRecord`, `Seeds::Registry`,
`Seeds::PlatformExport`, `Api::ApplicationResource`.

## Model audit

| Model | Platform scope | Seed type | API | Policy |
|---|---|---|---|---|
| `Post` (changed) | `PlatformRecord` | `post` | `posts` | `PostPolicy` |
| `Category` (changed) | `PlatformRecord` | `category` | `categories` | `CategoryPolicy` |
| `Categorization` | `PlatformRecord` | `categorization` | through its owner | through its owner |
| `Comment` (changed) | `PlatformRecord` | `comment` | `comments` | `CommentPolicy` |
| `CommentConfig` (changed) | now `PlatformRecord`, `platform_id` backfilled | `comment_config` | none | through its post |
| `PostReadState` (new) | `PlatformRecord` | `post_read_state`, full export only | `post_read_states`, own records | `PostReadStatePolicy` |

## Access contracts

`posts.yml` (F1) and `categories.yml` (F4) are new.

## Diagrams

- [Category colours](../../diagrams/source/forum_category_color_flow.mmd)
- [Reply creation](../../diagrams/source/forum_reply_create_flow.mmd)
- [Rich replies and reply-to](../../diagrams/source/forum_rich_reply_flow.mmd)
- [New and unread](../../diagrams/source/forum_unread_flow.mmd)
- [Reply moderation states](../../diagrams/source/forum_reply_states.mmd)
- [Topics listing](../../diagrams/source/forum_topics_listing_flow.mmd)
- [Seed export and planting](../../diagrams/source/forum_seed_export_flow.mmd)
- [Models and associations](../../diagrams/source/forum_posts_models_erd.mmd)

## Out of scope

Mentions, a second board or forum content type, public (signed-out) topic lists, migration from other
forum software.
