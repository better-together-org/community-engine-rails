# Publications: periodicals with volumes, issues and contributor credits

Communities that publish a periodical can only hold it as plain pages today. This adds reusable publication records
on the existing authorship system, built in small pull requests into `feat/publications`.

## Stories and acceptance criteria

| Story | Criteria |
|---|---|
| **Reader**: I browse and read issues | **AC-P1** publication, volume and issue pages list only what I may see, at 360 px and by keyboard. **AC-P2** I read the PDF in the page and can open it at an article's start page. **AC-P3** search finds an article title |
| **Volunteer editor**: I add an issue without technical help | **AC-P4** I create an issue, choose its PDF, and add contents rows with authors and pages in one form. **AC-P5** errors are clear and lose nothing. **AC-P6** others are refused by screen, URL and API |
| **Contributor**: my work is credited | **AC-P7** credits are grouped by role. **AC-P8** my profile lists what I may show and the contributor index counts it. **AC-P9** entering back issues never credits the person typing |
| **Operator**: content is portable and separate | **AC-P10** nothing crosses platforms. **AC-P11** a web export holds what the manager can view, a full export everything; planting is add-only, silent and repeatable |
| **Integrator** | **AC-P12** the API enforces the same rules |
| **Everyone** | **AC-P13** every new or changed view passes axe (WCAG 2.0 and 2.1, A and AA), in en, es, fr and uk |

Each criterion has a model, request, policy or job spec and a Capybara spec naming its id.

## Reused without change

The `Authorship` table (person or robot, any record, role, contribution type, position, `details` JSON; no
migration), `Authorable`, the byline and person mention partials, the contribution fieldset and its Stimulus
controller, `Authorship.with_creator`, the `inherit/on/off` display setting, the authorship seed type and API
resource, the uploads and PDF reader block.

## Changes to authorship

| Today | Change |
|---|---|
| Byline shows authors only | a credits partial grouped by role |
| One global role list, English-only labels | add `photographer`, `artist`, `cover_artist`; each model declares its roles; labels translated |
| Page and Post are hard-coded in profile and contributor code | one registry of authorable models, each read through its policy scope |
| The contributor picker lists every person, unscoped, on every row | on-demand search through the existing `content/blocks#resource_search`, opened to roles that write content and limited to records each may view |
| No page numbers on a credit | a "pages" field stored in `details` |
| The same person can be credited twice in one role; a credit's platform is not checked | uniqueness and platform validation |

Publication records never credit their creator automatically. Pages and posts keep their authors-only byline.

## Models

All four are platform records (`platform_id` required), with policies and API resources.

```mermaid
erDiagram
  Community ||--o{ Publication : publishes
  Publication ||--o{ PublicationVolume : has
  PublicationVolume ||--o{ PublicationIssue : has
  PublicationIssue ||--o{ PublicationArticle : contains
  Upload ||--o{ PublicationIssue : "PDF of"
  PublicationIssue ||--o{ Authorship : credits
  PublicationArticle ||--o{ Authorship : credits
  Publication ||--o{ Authorship : credits
```

| Model | Key fields | Credits |
|---|---|---|
| `Publication` | identifier, title, description, slug, community, privacy, published_at, cover | editor |
| `PublicationVolume` | publication, number, year, optional title and description, cover | none |
| `PublicationIssue` | volume, number, issue_date, title, overview, upload, page_count, cover, privacy, published_at | editor, photographer, artist, cover_artist |
| `PublicationArticle` | identifier, issue, title, start_page, position, summary | author, translator, photographer, artist |

Identifiers, slugs and numbers are unique per platform or parent. A child, its community, its upload and its credits
must be on the parent's platform. Every query, search, sitemap, picker, job and block is platform scoped.

## Seed packets

| Type | Found again by | Points at |
|---|---|---|
| `publication` | identifier | community |
| `publication_volume` | number within publication | publication |
| `publication_issue` | number within volume | volume, upload |
| `publication_article` | identifier | issue |
| `authorship` (widened) | contributor, record, role, type | person; page, publication, issue or article |
| `content_block` | as today | the new publication issues block points at a publication |

Planting is add-only, repeatable without duplicates, credits nobody automatically and sends nothing.

## Access rules

Policies follow the posts policy: a platform manager's role covers the platform's editorial community and published
non-private records, not private or draft records in another community. No new permissions or role seeds.

| Action | Who |
|---|---|
| Create, edit, delete publications, volumes, issues, articles and credits | that community's content managers; platform managers within the rule above |
| Read | published records the viewer is entitled to; a child is never more visible than its parent; drafts to writers only |
| Issue PDF | the existing upload policy; the form warns when a public issue points at a non-public file |
| Credited name | named as bylines are today; linked only when the viewer may open the profile |
| Contributor picker | writers of the record; only people the policy scope shows them |
| Report | signed-in people, on issues and articles |

A `publications` access contract lands with the policies, and the `people` and `platforms` contracts are updated
where behaviour changes.

## Delivery

| Step | Content |
|---|---|
| P1 | authorship changes, proven on pages and posts |
| P2 | the four models, platform isolation, policies, access contract |
| P3 | seed types, web and full export |
| P4 | public pages, reader, credits, SEO, sitemap, search (one page per issue, no tabs) |
| P5 | management forms |
| P6 | profile section, contributor index, publication issues block |
| P7 | API resources |

## Diagrams and screenshots

Diagrams come in three kinds: **process** (who does what, with decisions), **flow** (how requests, jobs and data
move, including refusals) and **model**. Every new or changed view has desktop and mobile screenshots, annotated and
plain; changed views also have before and after. A gap blocks the merge.

| Step | Process diagrams | Flow and model diagrams | Views to capture |
|---|---|---|---|
| P1 | an editor credits contributors | credit save and validation; grouped display; contributor search; authorship model | page and post forms (contributors), pages and posts with bylines, profile contributions tab, people block |
| P2 | who may create and publish each record | policy decision tree; platform isolation; four-model diagram | none (no views) |
| P3 | an operator moves a periodical to another platform | export; planting, repeat and refusal paths | export screens, if changed |
| P4 | a reader finds and reads an issue | page request and privacy checks; PDF delivery; search and sitemap | publication list, publication, volume, issue, article reference, reader, search results, empty states |
| P5 | a volunteer editor adds an issue, start to publish | form save with nested contents rows; errors | every new and edit form, contents editor, error, warning and delete states |
| P6 | a contributor's work appears on their profile | profile and index queries; block rendering | profile section, contributor index, block and its editor |
| P7 | an integrator manages an issue by API | API authorization and agent credentials | none (no views) |

The pull request into `main` carries the matrix of every view to its screenshots and every workflow to its diagrams.

## Merge order

This branch contains these open pull requests, which should merge into `main` first, after which `main` is merged
back here: #2475, #2476 then #2487, #2478 then #2479 then #2481, #2477, #2504 then #2507. P3 also depends on the
viewer-scoped export rules in #2502.
