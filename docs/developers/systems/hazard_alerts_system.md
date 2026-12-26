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
polygon, the settlement is treated as out of date so a page never claims there are no alerts.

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
- Return `complete: false` for a truncated or partly unreadable response.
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
