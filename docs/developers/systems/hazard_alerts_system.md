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
