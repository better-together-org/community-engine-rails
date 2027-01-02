# API contract: complete, working and self-maintaining API documentation

## Problem

The committed OpenAPI file describes about 20 of several hundred machine operations. Nothing in CI compares it with the
code. The documentation page does not load in host applications, and the file names a local development server.

## Outcome

A public reference covering every machine endpoint and MCP tool, served by each platform, that CI keeps in step with
the code.

## Design

One generator builds the document from the running application. It replaces the hand-written rswag specs.

| Part | Source |
|---|---|
| Paths and methods | Rails route table |
| Attributes, relationships, filters, writable fields | JSON:API resources |
| Field types | Model columns; virtual fields are declared, or generation fails |
| Authentication and scopes | Controller callbacks and declared OAuth scopes |
| Summaries, examples, custom endpoints | YAML in `config/api_contract/` |
| MCP tool reference | Tool descriptions, access tiers and argument schemas |

CI checks:

1. **Freshness:** the regenerated file equals the committed one.
2. **Completeness:** every route and tool is described and exercised; the list of known gaps may only shrink.
3. **Truth:** request specs validate real requests and responses against the document (`openapi_first`).
4. **Compatibility:** a breaking change needs a stated reason.

The page is a Community Engine controller with vendored Swagger UI assets and server URL `/`.

## Delivery

Work pull requests target `feat/api-contract`, one at a time.

| PR | Delivers |
|---|---|
| W1 | Route inventory |
| W2 | Documentation page |
| W3 | Generator, checks, CI guard, contributor rules |
| W4 | Access specs for relationship routes |
| W5 to W8 | v1 endpoints: people and membership; content; exchange and events; geography, navigation, operations |
| W9 | Authentication, OAuth, federation, inbound email, metrics |
| W10 | MCP tool reference |
| W11 | Host application support; remove the superseded specs, tasks and documents |

No new models, tables or seed types.
