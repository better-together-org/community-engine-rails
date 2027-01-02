# Publications

Periodicals held as records: a publication has volumes, a volume has issues, an issue has a PDF and a contents list of
articles. Credits use the authorship system. Access rules are in the
[publications access contract](../../reference/access_contracts/publications.md), and moving records between platforms is
covered by the [seed packet protocol](seed_packet_protocol.md).

## Public pages

| Address | Shows |
|---------|-------|
| `/publications` | publications the visitor may read |
| `/publications/:identifier` | the publication, its credits, volumes and issues |
| `/publications/:identifier/volumes/:number` | one volume and its issues |
| `/publications/:identifier/volumes/:number/issues/:number` | the issue: reader, download, and Overview and Contributors tabs |

A record the visitor may not see returns 404. Drafts are shown only to those who may write them. The reader and the
"Page N" links appear only when `UploadPolicy#download?` allows the file. Adding `#page-N` to an issue address opens the
reader at that page.

The **Overview** tab lists each article with its authors. The **Contributors** tab groups credits by page: work on the
whole issue first, then each page (from a credit's `pages` field, or the article's start page), then work whose page is
not recorded. A page may carry a picture (`PublicationIssuePage`), added on the issue form as image files whose names end
with the page number, or planted by a seed packet. Pictures show the file's content, so they are served only to someone
who may read the issue and download its file.

Publications, issues and articles are searchable, filtered by the same policy scopes. An article result links to its page
in the issue. Public publications and issues are listed in the platform's sitemap. Signed-in people can report an issue.

## Managing publications

A community's content managers add and edit its publications, volumes and issues from the public pages. The issue form
holds everything about one issue: its file (chosen from those already added, or sent with the form), its contents rows
and their credits. Starting something new asks for the content publishing agreement, as posts do. An article's title is
entered in the language the editor is working in.

A file must be a PDF by content, and one the editor may use. A readers' file has to be public: a public issue pointing
at a private file saves with a warning.

## Credits on profiles and pages

- **Profile:** the Contributions tab lists issues the viewer may read in which the person is credited, on the issue or on one of its readable articles, with the roles held. Being credited gives the person no access of its own.
- **Contributor index:** the people block's contributors filter counts credits on publications, issues and articles as well as pages and posts.
- **Publication issues block:** a page block listing the latest published issues of one publication (1 to 24, default 4). It shows nothing to a viewer who may not open the publication, and never reaches another platform's publication. It travels in seed packets as a `content_block` pointing at its `publication`.

## API

`publications`, `publication_volumes`, `publication_issues` and `publication_articles` under `/api/v1`, governed by the same policies as the screens.

- A parent (`community_id`, `publication_id`, `publication_volume_id`, `publication_issue_id`) is named on create and cannot be changed.
- `description`, `overview` and `summary` are HTML. `upload_id` must be a PDF the writer may choose, or the one the issue already has.
- Credits go through the `authorships` endpoint, which only platform managers may use; community content managers credit people on the screens.
- An OAuth token needs the `read` scope to read and `write` to change records.
- A platform manager who does not manage the community cannot unpublish or hide a record over the API; use the screens.
- A credential limited to one community reads only that community's publications and cannot create volumes, issues or articles.

## Diagrams

```mermaid
flowchart TD
  start([Content manager]) --> agreed{Publishing agreement accepted?}
  agreed -->|No| agreement[Read and accept it] --> form
  agreed -->|Yes| form[New issue form on the volume]
  form --> file{Where is the PDF?}
  file -->|Already added| choose[Choose it from the list]
  file -->|On my computer| send[Attach it to the form]
  choose --> rows[Add contents rows with pages and contributors]
  send --> rows
  rows --> save{Save}
  save -->|Something is wrong| errors[Errors listed, entries and sent file kept] --> rows
  save -->|Public issue, private file| warn[Saved, with a warning that readers cannot open the file]
  save -->|Saved| page([Issue page])
  warn --> page
```

```mermaid
flowchart TD
  start([Reader]) --> way{Starts from}
  way -->|Publication list| list[Choose a publication]
  way -->|Search| hit[Choose an article, issue or publication]
  way -->|Shared address| issue
  list --> pub[Choose a volume or issue]
  pub --> issue[Issue page]
  hit --> issue
  issue --> file{May download the file?}
  file -->|No| contents[Read the overview, or contributors by page]
  file -->|Yes| choice{Read or download}
  choice -->|Read| reader[Reader opens in the page, at an article's page if one was chosen]
  choice -->|Download| save[Save the PDF]
  reader --> contents
  contents --> tabs{Overview or Contributors}
  tabs -->|Contributors| bypage[Whole issue, then each page with its picture]
```

```mermaid
flowchart TD
  req[GET /publications/...] --> found{Record on this platform?}
  found -->|No| nf[404]
  found -->|Yes| policy{Policy show?}
  policy -->|No| nf
  policy -->|Yes| scope[Children read through their policy scope]
  scope --> page[Page]
  page --> dl{UploadPolicy download?}
  dl -->|No| noreader[No reader and no page links]
  dl -->|Yes| reader[Reader loads the file from /f/id]
  search[GET /search] --> sscope[Results filtered by each model's policy scope]
  sscope --> page
  gen[Sitemap job] --> public[Published, public records within the privacy ceiling]
  public --> xml[Publication and issue addresses]
```

- Adding an issue: [source](../../diagrams/source/publication_editing_process.mmd), [PNG](../../diagrams/exports/png/publication_editing_process.png), [SVG](../../diagrams/exports/svg/publication_editing_process.svg)
- Reading process: [source](../../diagrams/source/publication_reading_process.mmd), [PNG](../../diagrams/exports/png/publication_reading_process.png), [SVG](../../diagrams/exports/svg/publication_reading_process.svg)
- Requests and privacy: [source](../../diagrams/source/publication_request_flow.mmd), [PNG](../../diagrams/exports/png/publication_request_flow.png), [SVG](../../diagrams/exports/svg/publication_request_flow.svg)
- Records: [source](../../diagrams/source/publication_records_model.mmd) · Access: [source](../../diagrams/source/publication_access_flow.mmd) · Seeding: [source](../../diagrams/source/publication_seed_flow.mmd)

### Credits and issues elsewhere

```mermaid
%% Where publication credits and issues appear outside the publication pages
flowchart TD
  subgraph profile[A person's Contributions tab]
    p1([Viewer opens a profile]) --> p2[Issues the viewer may read]
    p2 --> p3{Person credited on the issue or a readable article?}
    p3 -->|No| p4[Issue is left out]
    p3 -->|Yes| p5[Issue with roles and credited articles]
  end
  subgraph index[Contributor index: people block]
    i1([Viewer opens the page]) --> i2[Readable publications, issues, articles, pages and posts]
    i2 --> i3[People credited on any of them]
  end
  subgraph block[Publication issues block]
    b1([Viewer opens the page]) --> b2{May the viewer open the publication?}
    b2 -->|No| b3[Say there are no issues]
    b2 -->|Yes| b4[Latest published issues, up to the chosen number]
  end
```

- [Mermaid source](../../diagrams/source/publication_credit_surfaces_process.mmd)

### API requests

```mermaid
%% Publication records over the API
flowchart TD
  req["/api/v1/publication... request"] --> who{Signed in or agent token?}
  who -->|No| deny401[401]
  who -->|Yes| limited{Credential limited to one community?}
  limited -->|Creating a volume, issue or article| deny403[403]
  limited -->|Reading| narrow[Publications of that community only, no volumes, issues or articles]
  limited -->|No| scope[Records through the policy scope]
  narrow --> policy
  scope --> policy{Policy allows the action?}
  policy -->|No| nf[404]
  policy -->|Yes| done[Read or saved, parent fixed at creation]
```

- [Mermaid source](../../diagrams/source/publication_api_flow.mmd)
