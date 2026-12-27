# Importing a large seed packet into a hosted platform

## Why

A platform created in the new platform wizard cannot import a large seed packet on a typical deployment:

- the archive is posted through the web server, which usually caps request size well below a real packet;
- it is kept in the web process's local `tmp/`, so a background worker on another container cannot read it, and the
  import job returns without saying why;
- the dry run unpacks and plans inside the web request;
- the wizard has no storage step, so imported files land in the host's default storage.

## Stories and acceptance criteria

| Id | As | I can | Accepted when |
|---|---|---|---|
| IMP-1 | operator | upload a packet of up to 2 GB | it goes straight to object storage in parts; a failed part retries; an interrupted upload resumes |
| IMP-2 | operator | have it checked and previewed without waiting on the page | verification and the dry run run in a job; the preview appears when ready |
| IMP-3 | operator | watch the import | phase and counts update live; a reload or lost socket shows the same state from the stored record |
| IMP-4 | operator | understand a failure | every failed or stuck import has a stated reason and a retry; no job returns silently |
| IMP-5 | operator | survive a deploy | an interrupted import leaves no half-imported platform and can be rerun; a rerun changes nothing |
| IMP-6 | operator | choose the new platform's storage first | the host default is stated plainly, or own storage must pass its connection test before an import |
| IMP-7 | steward | know imported files are readable | files still waiting for a security scan are counted and listed |

## What is reused

`Seeds::Plant`, `PacketArchive`, `BlobPolicy`, `Manifest`, `Signature` (all checks unchanged), the new platform wizard,
`StorageConfiguration` with its form and connection test, `StorageResolver`, the Redis Action Cable adapter and Turbo
Streams.

## Work pull requests

| Id | Delivers | Criteria |
|---|---|---|
| I1 | `SeedImport` record, staging in private Active Storage, verify, preview and import as jobs | IMP-2, IMP-4, IMP-5 |
| I2 | Live status over Turbo Streams with a slow poll as fallback | IMP-3 |
| I3 | Storage wizard step | IMP-6 |
| I4 | Multipart, resumable, direct-to-storage upload | IMP-1 |
| I5 | Release of clean review records and the waiting-files list | IMP-7 |
| I6 | Export through the same record and private storage (after the requester-scoped export work merges) | IMP-3, IMP-4 |

## Design notes

- `SeedImport` is a `PlatformRecord` for the target platform: status (`uploading`, `verifying`, `previewed`,
  `planting`, `completed`, `failed`, `cancelled`), phase, done and total counts, report, confirmer. It is operational
  state: it is not seed exported, and it has no public API in this stage.
- Planting stays one transaction. Progress is written on a separate connection so it is visible while planting.
  Files already uploaded by a rolled back planting are purged.
- A job that stops reporting for longer than its timeout is marked failed and can be retried.
- The archive is deleted after success, on cancel, and after 7 days.
- The stored object can change after upload, so a download stops at the uploaded size, and planting refuses bytes
  whose SHA-256 differs from the one recorded at preview.
- Saved storage keys are not reused for a different endpoint.
- With S3 storage the browser uploads in signed parts straight to the bucket; other storage keeps the form upload.
  The app adds a `PUT` rule for its own address to the bucket's CORS rules, keeping the others, and the wizard page
  adds the bucket to `connect-src`. A key that may not manage CORS needs the rule added by the bucket's owner.
- The bucket must be reachable from the operator's browser at its configured endpoint.

## Access

| Surface | Who | Never |
|---|---|---|
| Staged archive and import record | the target platform's steward; the host operator while the platform is a draft | a public URL; kept after import |
| Draft platform storage settings | host operator until the wizard is finished | changing a launched platform's storage without that platform's permission |
| Live status stream | the same people as the record | subscription by anyone else |

## Merge order

This branch includes the wizard naming and publishing agreement fix (#2493); merge that first. Export work (I6) waits
for the requester-scoped export in #2501, whose viewer check and requester-only download are kept.

## Diagrams

- Who does what: [`seed_import_wizard_process.mmd`](../../diagrams/source/seed_import_wizard_process.mmd)
- Request and job flow: [`seed_import_job_flow.mmd`](../../diagrams/source/seed_import_job_flow.mmd)
- Model: [`seed_import_model.mmd`](../../diagrams/source/seed_import_model.mmd)
- Live status: [`seed_import_live_status.mmd`](../../diagrams/source/seed_import_live_status.mmd)
