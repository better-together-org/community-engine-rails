# Geocoding resolver and regional overrides

`GeocodingJob` asks `BetterTogether::Geography::Geocoding::Resolver` which geocoder answers for a record. With no configuration the behaviour is unchanged: `geocodable.geocode`, then one `Geocoder.search` for the raw result. Stage 0 specs (`geocoding_job_baseline_spec.rb`) pin that and pass unchanged.

## Flow

The geocoding step of the [geography system flow](../../diagrams/source/geography_system_flow.mmd) ([PNG](../../diagrams/exports/png/geography_system_flow.png), [SVG](../../diagrams/exports/svg/geography_system_flow.svg)) shows regional selection, the HMAC cache and the fallback decision.

## Configuring a regional override

```ruby
# config/initializers/better_together.rb
BetterTogether.geocoding.regional_override(
  label: 'atlantic',
  countries: %w[Canada], regions: ['Newfoundland and Labrador'],
  host: 'nominatim.internal', use_https: true, ca_file: '/etc/ssl/internal-ca.pem',
  timeout: 5, http_headers: {}, fallback: :default, fallback_non_public: false
)
```

- A record matches when its address country or state/province equals an entry (accents, case and punctuation ignored). Events use their located place and its address. A record counts as public only if every record its query text comes from (itself, its address, its located place) is public.
- Settings live on an instance of `RegionalNominatim`, a `Geocoder::Lookup::Nominatim` subclass. Nothing global changes and the gem's own cache is not used. `ca_file` is applied through `configure_ssl!`.
- Results are cached in `Rails.cache` under an HMAC of the query, so keys never hold address text.

## Fallback

| Regional outcome | Public record | Non-public record |
|---|---|---|
| Connection error, timeout, 429, 5xx, no match | falls back to the default geocoder (`fallback: :default`) | no fallback unless `fallback_non_public: true`; result is "no match" |
| `fallback: :none` and host failure | error is raised so the job retries | same |

Non-public records are not sent to a different third party by surprise, which is why they do not fall back by default.

## Observability

Each resolution emits `geocoding.better_together` with `geocoder`, `outcome`, `geocodable_type` and `public`. It never carries address text. `metadata['geocode']['geocode_source']` records the override label when a regional host answered; the rest of the shape is unchanged, so `HierarchyResolutionJob` is untouched.

## Not in this change

Standing up the regional Nominatim host and the proxy cutover are infrastructure work (Stage 1b). Where private-place results are stored follows the spatial data design (PR #2406) once that is implemented.
