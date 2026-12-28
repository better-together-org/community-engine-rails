# Weather

`Weather::Source` (an adapter and its settings) covers settlements through `Weather::Location` (the source's place
code, an optional history station and a time zone). Stewards switch them on and off from the host dashboard.

## Loading sources and locations

Keep them in `config/weather/sources.yml` in the host app:

```yaml
environment_canada:
  adapter: environment_canada   # a key in Weather::Registry
  config: { language: en }
  locations:
    corner-brook:               # settlement identifier
      external_ref: NL/s0000221
      observation_station_ref: '8401298'
      time_zone: America/St_Johns
```

```bash
bin/rails better_together:weather:load           # dry run
APPLY=1 bin/rails better_together:weather:load   # write; FILE=path for another file
```

It only creates what is missing. A new location queues its first refresh and history backfill, so apply where the
weather queue is being worked.
