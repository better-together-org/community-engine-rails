# API contract

`swagger/v1/swagger.yaml` is the public description of the API, served at `/api/docs`. It is generated, and CI fails
when it falls behind the code.

## Where each part comes from

| Part of the document | Source |
|---|---|
| Paths and methods | the engine's route table |
| Attributes, filters, relationships, writable fields | JSON:API resource classes |
| Field types | model columns; other fields are declared in the resource's YAML file |
| Required OAuth scopes | `require_oauth_scopes` in the controller |
| Tags, summaries, public actions | `config/api_contract/resources/<name>.yml` |
| Endpoints that are not JSON:API resources | `config/api_contract/paths/*.yml` |
| Routes left out on purpose, with a reason | `config/api_contract/excluded.yml` |
| Operations not yet documented | `config/api_contract/gaps.yml` |

![Contract sources](../diagrams/exports/png/api_contract_sources.png)

## MCP tools

`/api/docs/mcp` lists the MCP tools of the running application, host and extension tools included. It is built on
each request from the tool classes, so there is no file to regenerate. Every tool needs a `description` and one access
tag (`public`, `authenticated` or `admin`), and every argument a description; `mcp_tool_catalog_spec.rb` enforces this for the engine's tools.

The page is public: it names admin and sign-in tools too, so a host app must not put anything private in a tool's name
or descriptions. Calling a tool still follows its tier and policies. With `MCP_ENABLED` off the page returns 404.

## Host applications

A host app documents its own additions by keeping `config/api_contract/` (same file names as the engine's):

- `paths/*.yml` for its own endpoints, including its own JSON:API controllers;
- `resources/<name>.yml` to declare types for attributes it adds to an engine resource;
- `gaps.yml` and `excluded.yml` for its own routes.

With that directory present, `rails better_together:api:{docs,check,verify}` (run from the host root) cover the engine
and host routes together and write the host's `swagger/v1/swagger.yaml`, which `/api/docs` then serves. To check real
responses, add `openapi_first` to the test group, `require 'better_together/api_contract/conformance'`, include
`BetterTogether::ApiContract::Conformance` in request specs, and run `bin/ci-api-contract-exercised tmp/api_contract
swagger/v1/swagger.yaml` from the gem.

## Changing the API

1. Change the route, resource or controller.
2. From `spec/dummy`, run `RAILS_ENV=test bin/rails better_together:api:docs`.
3. Add or update a request spec for each operation. Every response a request spec receives is checked against the
   document, and an undeclared field or status fails the example.
4. Run `bundle exec prspec spec/api_contract`.

![Contract checks](../diagrams/exports/png/api_contract_checks.png)

To document an endpoint listed in `gaps.yml`, add its resource or path file, delete the line from `gaps.yml`,
regenerate and add the request spec.

## What CI checks

| Check | Fails when | Where |
|---|---|---|
| Freshness | the committed file differs from a regenerated one | `spec/api_contract` |
| Completeness | a route is neither documented, a known gap nor excluded | `spec/api_contract` |
| Truth | a response does not match the document | every request spec |
| Exercise | no spec received a successful response from a documented operation | `bin/ci-api-contract-exercised` |
| Gaps | an entry was added to `gaps.yml` | `bin/ci-api-contract-guard` |
| Compatibility | an operation, parameter, field or success status was removed, a type changed, or something became required | `bin/ci-api-contract-guard` |

A resource YAML file also takes `write_only`, `restricted`, `read_only` and `types`.
Timestamps are always read-only. A status the operation does not list fails the response check.

If a resource returns only the `id` for a record the caller cannot open, name that check in `visibility_check`
(`people.yml` does), so the generator still lists the public fields.

Relationship reads (`/{resource}/{id}/{name}` and `/{resource}/{id}/relationships/{name}`) need nothing written by
hand: they are generated from the routes and `spec/api_contract/conformance/relationship_reads_spec.rb` reads each
one. A new source resource needs a record in that spec.

An intended breaking change needs this line in the pull request body:

    breaking API change: <what breaks and what callers should do>
