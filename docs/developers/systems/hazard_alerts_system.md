# Hazard alerts

Official warnings for settlements. The core (`BetterTogether::HazardAlerts`) knows no service or country; each
`Source` names a **provider** that returns normalized alerts in Common Alerting Protocol terms with its own level
scheme. Weather is the first category, not a limit.

![Hazard alert models](../../diagrams/exports/png/hazard_alerts_erd.png)

## Ingest

![Hazard alert ingest](../../diagrams/exports/png/hazard_alerts_ingest_flow.png)

An alert is only removed when its source says so in a complete response, or its expiry passes.

## Matching a settlement

A `Coverage` links a source to a settlement. With `area_codes` it matches by code. Without them it matches the
settlement point against the alert polygon. If the settlement has no point, or the source lists an alert with no
polygon, the page says it cannot confirm which alerts apply, so it never claims there are none.

| Status | When | What the page says |
|---|---|---|
| not covered | no enabled source covers the settlement | no alert section |
| out of date | a source has had no successful check for 20 minutes | may be out of date, with the official link |
| unconfirmed | alerts cannot be matched to this place | cannot confirm, with the official link |
| alerts | at least one current alert matches | the alerts, most serious first |
| clear | every source is fresh and matchable, nothing matches | no alerts, with the time checked |

## Data model

All tables are prefixed `better_together_hazard_alerts_` and use UUID keys.

| Table | Field | Meaning |
|---|---|---|
| `sources` | `identifier` | unique name of the feed |
| `sources` | `provider_key`, `config` | which adapter, and its settings |
| `sources` | `enabled` | polled and shown only when true |
| `sources` | `last_success_at`, `last_error_at`, `last_error` | health of the last checks |
| `alerts` | `source_id`, `external_key` | identity; one open row per pair |
| `alerts` | `category`, `event_code`, `severity`, `urgency`, `certainty` | CAP vocabulary |
| `alerts` | `level_key` | a level in the provider's scheme; unknown keys show first |
| `alerts` | `texts`, `default_language`, `official_url` | title, type, area name, description and instruction by language |
| `alerts` | `area_codes`, `area`, `area_checksum` | zone codes, optional PostGIS multipolygon, change detection |
| `alerts` | `issued_at`, `effective_at`, `ends_at`, `expires_at` | times the source gave |
| `alerts` | `ended_at`, `last_seen_at` | closed rows are history; when the feed last listed it |
| `coverages` | `source_id`, `settlement_id`, `area_codes` | what a source covers; one row per pair |

A source has many alerts and many coverages; each coverage belongs to one settlement.

## Configuring

`config/hazard_alerts/sources.yml` in the host app:

```yaml
my-feed:
  provider: my_service          # a key in HazardAlerts::Registry
  config: {}
  coverages:
    my-town:                    # settlement identifier
      area_codes: [zone-1]      # optional
```

```bash
bin/rails better_together:hazard_alerts:load           # dry run
APPLY=1 bin/rails better_together:hazard_alerts:load   # write; FILE=path for another file
```

`BETTER_TOGETHER_HAZARD_ALERTS_ENABLED=false` turns the feature off; so does the host platform setting
`hazard_alerts_enabled`.

## Writing a provider

Subclass `HazardAlerts::Providers::Base`, implement `fetch(scope)` and `level_scheme`, register it with
`HazardAlerts::Registry.register('my_service', 'MyApp::MyServiceAlerts')` inside `config.to_prepare`, and pass the
`'a hazard alert provider'` shared examples (`spec/support/hazard_alerts/provider_contract.rb`).

- `external_key` is the alert's identity across fetches; the provider decides what it is.
- Return `complete: false` for a truncated response: nothing is then stored or closed.
- Never guess a level: pass through what the service publishes. Unknown keys show first, neutrally styled.

An entry a provider cannot read is counted in `Result#unreadable`: the others are stored, nothing is closed and
the source counts as failed. A provider may also reject its settings through `config_error`.

## Environment Canada (`environment_canada`)

Weather alerts from the `weather-alerts` collection on `api.weather.gc.ca`. Set `config: { province: 'NL' }` to read
one province. Quote the code: YAML reads an unquoted `ON` as `true`, and an unknown code is refused. Area codes are forecast zone ids (the `FEATURE_ID` of `public-standard-forecast-zones`).

| Feed | Stored |
|---|---|
| `risk_colour_en` red, orange, yellow | level, as published |
| no colour on a statement | `statement` level |
| no colour on anything else | unknown level (shown first) |
| `impact_en` Moderate, High, Extreme | CAP severity Moderate, Severe, Extreme |
| `status_en` | ended only when `ended`; `issued`, `continued` and `changed_from` are live |
| `feature_id` and `alert_code` | identity |

English and French text come from the feed. Data licence: ECCC Data Services End-use Licence (attribution shown).

```mermaid
flowchart LR
    subgraph Service
        F[weather alert feed]
        G[another country's feed]
    end
    subgraph Providers
        E[EnvironmentCanada client and parser]
        H[a host or future provider]
    end
    subgraph Core
        N[AlertData in CAP terms]
        S[LevelScheme]
        R[RefreshSource]
        DB[(alerts)]
    end
    F --> E --> N
    G --> H --> N
    E -. declares .-> S
    H -. declares .-> S
    N --> R --> DB
    S --> V[pages and map]
    DB --> V
```

[Source](../../diagrams/source/hazard_alerts_provider_flow.mmd) · [PNG](../../diagrams/exports/png/hazard_alerts_provider_flow.png) · [SVG](../../diagrams/exports/svg/hazard_alerts_provider_flow.svg)

## Pages

A covered settlement shows alerts above its page tabs and on its weather tab. Host stewards manage sources in the
"Hazard alerts" section of the host dashboard's Weather tab. Partials take labels and colours from the provider's
level scheme, so a new provider needs no view changes.

### Resident flow

```mermaid
flowchart TD
    A[Resident opens a settlement page] --> B{Covered by an enabled source?}
    B -- no --> C[No alert section]
    B -- yes --> D{Every source checked in the last 20 minutes?}
    D -- no --> E[Out of date notice and official link]
    D -- yes --> K{Can alerts be matched to this place?}
    K -- no --> L[Cannot confirm notice and official link]
    K -- yes --> F{Any current alert?}
    F -- no --> G[No alerts, with the time checked]
    F -- yes --> H[Alerts, most serious first]
    E --> I{Any stored alert?}
    L --> I
    I -- yes --> H
    H --> J[Read the full text or follow the official link]
```

[Source](../../diagrams/source/hazard_alerts_resident_flow.mmd) · [PNG](../../diagrams/exports/png/hazard_alerts_resident_flow.png) · [SVG](../../diagrams/exports/svg/hazard_alerts_resident_flow.svg)

### Steward flow

```mermaid
flowchart TD
    A[Host steward opens the Weather tab] --> B[Hazard alerts section]
    B --> C[Each source: settlements, last check, last error]
    B --> D[Turn alerts or one source on or off]
    D --> E[Confirm step]
    E --> F[Switch saved and recorded in the change trail]
    F --> G{Off?}
    G -- yes --> H[No polling and nothing displayed]
    G -- no --> I[Checked again within 5 minutes]
```

[Source](../../diagrams/source/hazard_alerts_steward_flow.mmd) · [PNG](../../diagrams/exports/png/hazard_alerts_steward_flow.png) · [SVG](../../diagrams/exports/svg/hazard_alerts_steward_flow.svg)

## Alerts page and map

`/hazard-alerts` lists every current alert from the enabled sources. It and settlement pages draw alert areas from
`/hazard-alerts/areas`; a provider with no polygons gets the list without a map.

```mermaid
flowchart LR
    DB[(current alerts with areas)] --> P[Alert policy scope]
    P --> A[AreaCollection: simplified GeoJSON with level colour and name]
    A -->|GET hazard-alerts/areas| M[Map controller layer]
    M --> S[Polygons, most serious on top; select for name and level]
    P --> L[List and legend rendered with the page]
```

[Source](../../diagrams/source/hazard_alerts_map_flow.mmd) · [PNG](../../diagrams/exports/png/hazard_alerts_map_flow.png) · [SVG](../../diagrams/exports/svg/hazard_alerts_map_flow.svg)

## Endpoints

Paths are under the reader's locale. Alerts are read-only: the feed owns them.

| Request | Who | Result |
|---|---|---|
| `GET /en/hazard-alerts` | anyone | every current alert, with map and legend |
| `GET /en/hazard-alerts/areas` | anyone | GeoJSON of every current alert area |
| `GET /en/hazard-alerts/areas?settlement_id=<uuid>` | anyone | areas for one settlement |
| `GET /en/host/weather/alerts/switch/confirm?enabled=false` | host steward | confirm step for the whole feature |
| `PATCH /en/host/weather/alerts/switch` with `enabled` | host steward | turn alerts on or off |
| `GET /en/host/weather/alerts/sources/<id>/confirm?enabled=false` | host steward | confirm step for one source |
| `PATCH /en/host/weather/alerts/sources/<id>` with `enabled` | host steward | turn one source on or off |

The public pages answer `404` while alerts are off or no source is enabled, and `areas` answers `404` for an unknown
settlement.

```http
GET /en/hazard-alerts/areas?settlement_id=0b6f0d2e-0000-0000-0000-000000000000

HTTP/1.1 200 OK
Content-Type: application/geo+json
Cache-Control: max-age=60, private
```

```json
{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "id": "4c1a9f3e-0000-0000-0000-000000000000",
      "geometry": { "type": "MultiPolygon", "coordinates": [[[[-58.0, 48.7], [-57.1, 48.7], [-57.1, 49.2], [-58.0, 48.7]]]] },
      "properties": {
        "title": "Wind warning",
        "area": "Corner Brook and vicinity",
        "lang": "en",
        "level": "Yellow",
        "colour": "#ffd700"
      }
    }
  ]
}
```

Features are ordered least serious first, so the most serious area is drawn on top. An alert without a polygon has no
feature but stays in the list.

## Performance and caching

- Pages read stored rows only. No request calls the provider.
- Lists leave the polygon column in the database (`Alert.without_area`).
- Map shapes are simplified in PostGIS to about 500 m before they are sent.
- The browser may reuse a successful `areas` response for one minute, privately. Errors are not cached.
- Query counts do not grow with the number of alerts; `alerts_page_spec.rb` checks this.
- `area` has a GiST index, and open alerts have a partial unique index on source and identity.
- The Environment Canada client reads 500 entries a page, at most 10 pages, with a 5 second connect and 20 second read
  timeout. A larger feed counts as incomplete.

### Jobs

| Job | Schedule | Queue | Does |
|---|---|---|---|
| `HazardAlerts::ScanJob` | every 5 minutes | `default` | queues one refresh per enabled source |
| `HazardAlerts::RefreshSourceJob` | from the scan | `default` | fetches and reconciles one source |
| `HazardAlerts::PurgeJob` | daily 05:15 UTC | `maintenance` | deletes alerts ended or expired over 90 days ago |

The refresh jobs do nothing while alerts are off. An expired alert the feed still lists is kept.

## Security and access

- Alerts are public warnings: anyone may read them; nobody may create, edit or delete one by hand.
- Host stewards (`manage_platform_settings`) see source health and switch sources on and off. Each change is recorded.
- The rules are in `config/access_contracts/hazard_alerts.yml` and tested by `spec/access_contract`.
- Feed text is escaped on pages, and map popups are built with `textContent`.
- Requests go through an SSRF filter to a fixed host. The only Environment Canada setting is an allow-listed province.
- No API key is needed. Requests identify themselves with a User-Agent; set `WEATHER_CONTACT` to your contact URL.
- No personal data is stored.

## Monitoring and troubleshooting

The steward section shows each source's last check, last error and covered settlements, and names settlements that
cannot be matched. Failures are logged with the prefix `[HazardAlerts]`.

Changes are published through `ActiveSupport::Notifications` as `issued.hazard_alerts.better_together`,
`updated.hazard_alerts.better_together` and `ended.hazard_alerts.better_together`, each with `alert_id` and
`source_id`.

```ruby
ActiveSupport::Notifications.subscribe('issued.hazard_alerts.better_together') do |*, payload|
  Rails.logger.info("new hazard alert #{payload[:alert_id]}")
end
```

```ruby
# In a console: sources that can no longer vouch for "no alerts"
BetterTogether::HazardAlerts::Source.enabled.reject(&:fresh?).map { |s| [s.identifier, s.last_success_at, s.last_error] }
# Refresh one source now
BetterTogether::HazardAlerts::RefreshSource.call(BetterTogether::HazardAlerts::Source.find_by!(identifier: 'my-feed'))
```

| Symptom | Likely cause | What to do |
|---|---|---|
| Pages say alerts may be out of date | the scheduler or worker is not running, or the fetch fails | check the `default` queue, then the source's last error |
| "the response was incomplete" | the feed was truncated or changed between pages | it retries on the next scan; stored alerts are untouched |
| "entries in the feed were unreadable" | the service changed a field | readable alerts are stored; update the provider |
| "could not be stored" | one alert failed validation or saving | read the message for its identity and error |
| "Cannot confirm" for one place | no area codes and no map point, or an alert with no polygon | add `area_codes` to its coverage, or a point to the settlement |
| `/hazard-alerts` answers `404` | feature off, or no enabled source | check the environment variable, platform setting and sources |
| Unknown level shown first | the service added a level | add it to the provider's level scheme |

A failed refresh never removes a stored alert. To stop all polling and display, turn alerts off in the steward
section or set `BETTER_TOGETHER_HAZARD_ALERTS_ENABLED=false`.
