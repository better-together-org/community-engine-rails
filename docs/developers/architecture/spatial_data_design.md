# Spatial data design: public points, private places and encryption

**Status:** design agreed 2026-11-28, not implemented. Tracks issues #1881 (PII and spatial encryption), #1790 and the v0.12.0 proximity-search criteria in #1621.

## Problem

Active Record Encryption stores ciphertext. Ciphertext cannot carry a PostGIS index or answer `ST_DWithin`, so "encrypt every coordinate" and "search nearby" cannot both be true for the same column. Today the engine has PostGIS geography columns only on maps (`center`, `viewport`); places such as addresses and spaces keep plain `latitude` and `longitude` floats or a point in metadata, with no spatial index and no radius search.

## Decision

Two tiers, chosen by the place's privacy.

1. **Public places** (public venues, settlements, buildings meant to be found): one plaintext geography point, `geography(Point, 4326)`, with a GiST index. Proximity search and map display use it directly.
2. **Private places** (a home address, a geocoded private photo, anything whose privacy is not public):
   - a **public point**, deliberately fuzzed to roughly 1 km, stored in plaintext in the same indexed column, so private places can still appear on coarse maps and in rough "near me" results without revealing the exact spot;
   - an **exact point**, stored encrypted (Active Record Encryption, non-deterministic), never indexed, never used in queries.

The exact point is shown only to the record's creator or owner. No standing role reads it. Staff, stewards and organizers see the fuzzed point at most. Any break-glass access is a separate, audited grant and follows the access-contract privacy rule (operate, safety review and disclose are separate).

## Rules

- **One query column.** All proximity, bounding-box and map queries use the public point. They never decrypt.
- **Fuzzing is applied once, at write time, and stored.** Re-fuzzing on every read would let repeated reads average out to the true location. The offset is chosen from a secure random source, uniform within a 1 km radius disc, and is regenerated only when the exact point changes.
- **Public places skip the second column.** The exact and public point are the same value, so there is nothing to encrypt.
- **Privacy changes move data.** Making a place private fuzzes the public point and moves the exact point into the encrypted column; making it public does the reverse after an explicit confirmation from the owner.
- **Geocoding output follows the same rule.** Geocoder results for private places go to the encrypted exact point, not to plaintext metadata (this also affects the geocoding resolver work in #1887).
- **Text fields are a separate decision.** Address line, city and similar text that search uses (for example host-app `pg_search` over address text) cannot be plain-encrypted without breaking that search. Treat public address text as plaintext and private address text under the same two-tier idea (a coarse public form, an encrypted full form).
- **Federation and API.** Federated and API responses carry the public point only. The exact point is never serialized.

## Data shape (sketch)

| Column | Type | Indexed | Contents |
|---|---|---|---|
| `point` | `geography(Point, 4326)` | GiST | exact point if public, fuzzed point if private |
| `exact_point_ciphertext` | encrypted text | no | exact point for private places, otherwise null |
| `point_precision` | enum string (`exact`, `fuzzed`) | no | how to read `point`, so UI can say "approximate area" |

Migrations follow repository rules: `create_bt_table` for new tables, guarded additive changes (`column_exists?`, `index_name_exists?`), and a backfill that is safe to rerun. A diagram update and `bin/export_schema_diagrams` accompany the schema change.

## Consequences for the v0.12.0 plan

- Proximity search criteria (M-AC1, D-AC3) become buildable on `point` once it exists.
- The first implementation step is the column and index on one model (Space) plus a `near`/`within_radius` scope, not encryption everywhere.
- Encryption of contact PII (#1881 part A) is independent and can proceed separately.

## Open questions

- Exact fuzz radius per place type (1 km is the agreed default; very sparse rural areas may need larger).
- Whether exact points can be shared by the owner with named people (a per-recipient grant) or only ever shown to the owner.
- Migration of existing float latitude and longitude values for private addresses.
