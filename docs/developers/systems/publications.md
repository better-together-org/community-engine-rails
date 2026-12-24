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
| `/publications/:identifier/volumes/:number/issues/:number` | the issue: reader, download, contents and credits |

A record the visitor may not see returns 404. Drafts are shown only to those who may write them. The reader and the
"Page N" links appear only when `UploadPolicy#download?` allows the file. Adding `#page-N` to an issue address opens the
reader at that page.

Publications, issues and articles are searchable, filtered by the same policy scopes. An article result links to its page
in the issue. Public publications and issues are listed in the platform's sitemap. Signed-in people can report an issue.

## Managing publications

A community's content managers add and edit its publications, volumes and issues from the public pages. The issue form
holds everything about one issue: its file (chosen from those already added, or sent with the form), its contents rows
and their credits. Starting something new asks for the content publishing agreement, as posts do. An article's title is
entered in the language the editor is working in.

A file must be a PDF by content, and one the editor may use. A readers' file has to be public: a public issue pointing
at a private file saves with a warning.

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
  file -->|No| contents[Read the contents and credits]
  file -->|Yes| choice{Read or download}
  choice -->|Read| reader[Reader opens in the page, at an article's page if one was chosen]
  choice -->|Download| save[Save the PDF]
  reader --> contents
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
