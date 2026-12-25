# Content monitoring providers

A provider is a scanning service that checks member-written text in addition to the in-application watch list.
None is configured by default, and Community Engine ships no vendor.

## Setting one up

The server operator registers providers in an initializer. The hosting kind is the operator's statement of
where the words go; it cannot be changed from the web.

```ruby
BetterTogether::ContentMonitoring.register_provider(
  BetterTogether::ContentMonitoring::WebhookProvider.new(
    name: 'local-scanner', label: 'Scanner on our server', hosting: :self_hosted,
    endpoint: 'https://scanner.example.org/scan', secret: ENV.fetch('SCANNER_SECRET') # 32 characters or more
  )
)
```

A safety reviewer then chooses it under Safety cases, Monitoring rules. Only self-hosted providers receive
anything; third-party ones receive nothing until members can consent.

Schedule `rake better_together:content_monitoring:retry_unscanned` (hourly is enough).

## Request

`POST` to the endpoint, with a JSON body holding only:

```json
{ "reference": "0b0f…", "text": "The words to check" }
```

No names, addresses or account identifiers are sent. The words themselves may contain personal information.

| Header | Value |
|---|---|
| `X-BT-Webhook-Event` | `content_monitoring.scan` |
| `X-BT-Webhook-Timestamp` | ISO 8601, UTC |
| `X-BT-Webhook-Signature` | hex HMAC-SHA256 of `timestamp.body` with the shared secret |

## Response

Any 2xx status accepts the submission. Include a verdict to answer at once, or leave the body empty and call back.

```json
{ "reference": "0b0f…", "verdict": "flagged", "category": "harassment", "severity": "high" }
```

`verdict` is `clean` or `flagged`. `category` is one of `spam_or_scam`, `harassment`, `hate_speech`,
`discrimination`, `fraud` or `other`. `severity` is `low` or `high`; high holds what a member posted.

## Callback

`POST {engine mount}/content-monitoring/callbacks/{name}` with the response body above and the same two
signature headers. The timestamp must be within five minutes. `401` means the signature was not accepted,
`404` an unknown reference. Only the first verdict for a reference counts.
