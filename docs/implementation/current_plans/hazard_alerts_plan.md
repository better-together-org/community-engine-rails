# Hazard alerts: implementation plan

## Context
Residents should see official warnings for their place, colour-coded and on a map, and must never be led to think "no alerts" when we do not know. The system must not be tied to one service or country: a source-neutral core in CE, with a provider adapter per service. Environment Canada (ECCC), with its colour-coded severity and alert polygons, is the first provider. A host app only configures it. Subscriptions and notifications are deferred.

## Architecture: the core knows no service

```
provider adapter  ->  normalized alert  ->  core (store, match, expire, show, map)
(ECCC today)          (CAP vocabulary + level scheme)
```

`BetterTogether::HazardAlerts`, separate from `Weather`, so a host can take alerts from one service and forecasts from another, and later add flood or wildfire sources.

**Weather is the only category built now.** Each alert carries a CAP `category` (`Met`, `Geo`, `Fire`, `Health`, `Env` and so on) set by its provider. Storage, matching, pages and map work for any category, and labels never assume weather. A later hazard type needs a new provider, not a new system; no filters or category screens are built until a second category exists.

**Provider contract** (`HazardAlerts::Providers::Base`, its own registry, hosts can register more):
- `fetch(scope)` returns normalized alerts plus whether the response was complete.
- Each alert: `external_key` (identity is the provider's decision), state (active or ended), CAP `category`, event code, type label, CAP `severity`, `urgency`, `certainty`, `level_key`, texts per language, area name, area codes, optional GeoJSON geometry, issued/effective/ends/expires times, official URL.
- `level_scheme`: the provider's ordered levels, each with key, rank, label and colour. Views render from the scheme and never test for a provider or colour name.
- `attribution`, `licence_url`, `languages`.
- A shared contract spec every provider must pass.

**ECCC provider:** reads `weather-alerts` on `api.weather.gc.ca`, filtered to a configured province (`NL`). Levels come from `risk_colour_en` as published (red, orange, yellow, none for statements); colours are never derived from impact and confidence. `impact_en` maps to CAP severity. Every status except `ended` is active (`changed_from` rows are live warnings). `external_key` is zone plus alert code.

**Proof of decoupling:** a spec-only second provider built from a US National Weather Service style payload (CAP fields, no colours, area codes and sometimes no polygon). It is not shipped as supported.

**Unknown level or field:** the alert still shows, sorted first, with neutral styling and its text, and the gap is logged.

**Matching a place:** configured area codes if the coverage has them; otherwise the settlement point inside the alert polygon (PostGIS, already enabled in CE).

**Notifications later:** when subscriptions are built, they subscribe to the alert events and reuse the platform's notice notifier and notification preferences, adding a kind with its own toggle. No second mechanism.

## Data
- `HazardAlerts::Source`: provider key, config, enabled, last successful fetch, last error.
- `HazardAlerts::Alert`: the normalized fields, area geometry, ended and last-seen times; one active row per source and `external_key`.
- `HazardAlerts::Coverage`: source, settlement, area codes.

Additive, idempotent migrations. `config/hazard_alerts/sources.yml` in the host, loaded by a task (dry run by default).

## Behaviour
Poll every 5 minutes, one job per source. Reconcile only after a complete response; a failed or partial one records the error and changes nothing. Ended alerts are purged after 90 days. Changes emit `ActiveSupport::Notifications` events, with no subscribers yet.

## Stories and acceptance criteria
**Resident**
1. Active alerts for a settlement show on its page and weather page: level colour and text label, type, area, issue time, full text, official link.
2. Ordered by level rank, then type.
3. A map draws the affected polygons in their level colours, with a legend; selecting one shows its name and level.
4. An alerts page maps and lists all active alerts in the source's region.
5. Everything on the map is also in a text list; levels are readable without colour; axe passes on desktop and mobile.
6. With a recent successful check and no alerts, the page says so and when it checked.
7. After 20 minutes without a successful check, it says alerts may be out of date and links to the official source. It never says "no alerts" then.
8. Ended or expired alerts disappear; a failed fetch never removes a stored alert before expiry.
9. French shows official French text; Spanish and Ukrainian show translated page text with English alert text marked `lang="en"`.

**Host steward**
10. Sees each source's last check and error, and each covered settlement.
11. Turning alerts or a source off stops polling and display.

**Developer of a host app**
12. Adds a provider by registering a class that passes the contract spec, with no core change.

## Reuse
Patterns from `Weather`: `Registry`, `Http` (bounded, SSRF-safe), job gating, `LoadLocations`, `StewardToggle`, `WeatherPolicy` steward check, the Weather dashboard tab (alerts section). Maps: the existing Leaflet `map_controller.js` and `maps.scss`, extended with a polygon layer. `Geography::Settlement` and its point. Existing settlement `_panel` and `_summary_card` partials.

## Access rules and model audit
| Who | Alerts, map, alerts page | Source health |
|---|---|---|
| Anyone who can see the platform's public place pages | read | no |
| Host steward (`manage_platform_settings`) | read | read; switch alerts and sources off |
| Anyone | no create, edit or delete (feed-owned) | |

Global like weather models (public government data), not `PlatformRecord`. No seed export or public API, since rows are a short-lived copy of a feed; the map's GeoJSON action uses the same policy. No member content. New access contract `config/access_contracts/hazard_alerts.yml`.

## Branches and PRs (CE)
Base `feat/hazard-alerts` off `github/main`, this plan in `docs/implementation/current_plans/` (no client names), draft PR to `main`.

- **W1 core:** models, provider contract and registry, matching, reconcile, jobs, retention, loader, contract specs, access contract. Diagrams: model, ingest flow.
- **W2 ECCC provider:** client, parser, level scheme, recorded fixtures (all statuses and colours, truncated, HTTP failure), second-provider proof, adapter authoring guide. Diagram: provider to core flow.
- **W3 pages:** alert list, level badges, settlement and weather pages, steward section, en/es/fr/uk. Diagrams: resident and steward process.
- **W4 map:** polygon layer, legend, alerts page. Diagram: map data flow.

Each view ships desktop and mobile screenshots, annotated and plain (before and after where changed): none, one, several levels, unknown level, out of date, map, alerts page, steward section. Each PR: local gates (targeted specs `WORKERS=3`, rubocop, brakeman, bundler-audit, i18n-tasks, contract check, `bin/check_diagrams`), signed commit, CI, review until no confirmed finding, squash into base.

## Defaults chosen
5-minute polling; 20-minute out-of-date threshold; 90-day retention; own on/off switch, inactive until a source is loaded; no site-wide banner, email, push or other shipped providers in this run.

## Verification
- Specs map criteria 1-12.
- A live read-only fetch for one province parses, and polygons render.

## Progress
- [ ] W1 core
- [ ] W2 ECCC provider
- [ ] W3 pages
- [ ] W4 map
