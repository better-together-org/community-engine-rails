# Seed packets that use the content blocks (nlmushrooms.ca as the worked case)

Status: plan, 2026-11-30. Owner: seed protocol work (PR #2435 stack).

## Problem

The nlmushrooms packet puts each page into one `Content::Html` block and carries images as `Upload` records that the HTML cannot reference. End users cannot maintain that: they cannot swap a picture, edit alt text, reorder a gallery or reuse an image without editing raw HTML. A packet should produce the same structure a steward would build by hand in the page editor.

## What the registry can carry today

`content_block` declares the base attributes, one translated field (`content`) and one attachment (`background_image_file`). Every subtype is written through those fields only, so these block types cannot be seeded with their own content:

| Block | Own fields it needs | Seedable today |
|---|---|---|
| Image | `media` (attachment), alt_text, caption, attribution, attribution_url | no |
| ImageGallery | heading, image_ids (Image block ids), layout, lightbox | no (ids are host specific) |
| FileDownload | label, description, upload_id | no (id is host specific) |
| Hero | heading, cta_text, cta_url, content (rich), `background_image_file` | partly (content only) |
| RichText | content (rich) | yes |
| CallToAction | heading, subheading, button labels and urls, body_text | no |
| Quote | quote_text, attribution_* | no |
| Alert | heading, body_text | no |
| Accordion | heading, accordion_items_json | no |
| Statistics | heading, stats_json | no |
| Events / Posts | event_scope / posts_scope (content_data) | yes (content_data) |
| NavigationAreaBlock | navigation_area_id | no (id is host specific) |
| Video / Iframe / Markdown / Mermaid | urls, captions, source text | no |
| Html | content | yes |

## Remediation 1: per-subtype capacity in the registry

The registry derives what a subtype may carry from the model, so every present and future block type is seedable without hand-maintained lists:

- translated fields: the subtype's own `translates` list;
- attachments: the subtype's `has_one_attached` and `has_many_attached` names;
- references: a new class method `Block.seed_references` returning `{ slot => { to:, many: } }`. `ImageGalleryBlock` declares `images` (many Image blocks), `FileDownloadBlock` declares `upload`, `NavigationAreaBlock` declares `navigation_area`. Each model gets a writer that stores the resolved ids in `content_data`, so a packet names records by key and the plant resolves them.
- A reference may be a list. The protocol gains `refs: { images: [content_block:a, content_block:b] }` with order preserved.

The planner, applier, snapshot and platform export all ask the definition for the fields of the record's own subtype.

## Remediation 2: reuse blobs

The packet already stores each file once, content addressed. Plant now keeps a per-run map from checksum to blob and attaches the same blob to every record that names it (Image block media, page feature image, event cover). Active Storage allows many attachments on one blob, and `Blob#purge` leaves a blob that still has attachments. Reuse never crosses platforms: the map lives for one plant of one platform.

## Remediation 3: the media library

Today the Image block picker lists only `Upload` records created by the signed-in person. Once images live in Image blocks that list is empty for them. The library becomes a platform query object that returns distinct image blobs from the platform's Image blocks, page feature images and uploads, released by content security, newest first, with the block caption or alt text as label. Choosing one fills `media_signed_id` (already supported), so the new block shares the blob. The rich text editor image insert uses the same query.

## Remediation 4: the HTML sanitizer

`BLOCK_HTML_TAGS` and `BLOCK_HTML_ATTRIBUTES` grow to the reasonable, non-executable set: `time`, `address`, `dl dt dd`, `small`, `sub sup`, `mark`, `abbr`, `cite`, `q`, `u s del ins`, `kbd samp var`, and the sectioning tags `article aside header footer main`; attributes `width height loading decoding datetime cite lang dir start type`. `picture`, `source`, `srcset` and `sizes` stay out until the image block covers responsive variants. Scripts, styles, forms, iframes, objects, `data-*` and event handlers stay out. Tests cover each added tag and that hostile input is still removed.

## Packet structure for nlmushrooms.ca

One page is a list of page blocks in reading order, each the narrowest block that fits.

| Source section | Block(s) |
|---|---|
| Home panel "about" (logo, intro) | Hero (logo as background or Image) + RichText |
| Home panel "foray" and "poster-sale" | Image (poster, alt, caption) + RichText + CallToAction (register or order) |
| Home panel "book" | Image (cover) + RichText |
| Foray page poster section | Image |
| Foray page registration button | CallToAction |
| Foray info and registration PDFs | FileDownload (upload ref) |
| Past forays directory (24 cards: poster, place, dates, links, report) | One EventsBlock (scope all, limit 50) over the Event records; built and verified (22 dated forays listed; 2009 and 2021 have no date in the source, so they are not listed) |
| Omphalina volume grids (issue cards: cover, label, PDF) | one FileDownload per issue; the cover is its `preview_image` |
| Resources media cards (image, title, text, link) | FileDownload with `preview_image` (G1, resolved) |
| Science and citation lists | RichText (semantic lists); custom classes such as `science-list` are dropped by the editor |
| Board, mission, bylaws, policies | RichText |
| Contacts | RichText + ContactDetail data |
| Page share image | Page `feature_image` attachment (already in the registry, not yet emitted) |

## Gaps that need their own packets or PRs

| Id | Gap | Remedy |
|---|---|---|
| G1 | No linked card block for resources and Omphalina issues | Resolved: FileDownload gains `preview_image` (first page of a PDF when poppler is installed); community-engine-rails #2450 |
| G2 | Image has no `link_url` for a poster that links to its page | Resolved: community-engine-rails #2449 (generator does not use it yet) |
| G3 | Gallery items cannot link or carry per-item text | No longer needed: cards are FileDownloads |
| G4 | Past forays need Event records with cover image, place and links | Event registry check (cover attachment, location) |
| G5 | Library does not list block images | Remediation 3 |
| G6 | `show_title` duplicates the page h1 in the body | generator drops the body h1 when the page shows its title |
| G8 | Events block needed an item limit above the default | Not a gap: `item_limit` is already configurable to 50 |
| G7 | Page `feature_image` not emitted by the generator | generator change |

## Order of work

1. Sanitizer (self contained).
2. Registry subtype capacity and list references, with planner, applier, snapshot, export and spec coverage.
3. Blob reuse in the attacher.
4. Media library query and picker.
5. Generator: restructure pages into blocks, emit images as block media, feature images and Event covers; verify round trip counts and blob counts.
6. G1 and G2 as separate small PRs (#2450 and #2449). Done.

Still open: undated forays 2009 and 2021, Hero and CallToAction for the home panels and registration buttons, address blocks stay Html until contact blocks exist, and the missing PDFs `Omphalina_XIV_No2.pdf` and `omphaline/App1.pdf`.
