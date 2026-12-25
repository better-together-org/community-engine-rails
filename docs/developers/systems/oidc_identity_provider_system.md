# OpenID Connect identity provider

A Community Engine platform can act as the sign-in provider for other apps. This page covers what exists now; the
[plan](../../implementation/current_plans/sso_identity_plan.md) lists what follows.

## Turning it on

The platform setting `identity_provider_enabled` is off by default. A manager turns it on in the platform form, on
the **Domains and sign-in** tab. A platform is a provider only when all of these hold
(`Platform#identity_provider_available?`):

- the setting is on;
- the platform is hosted by this app (`locality: local`);
- the app has Active Record encryption keys.

Otherwise discovery and the key set answer `404`. Upgrading changes nothing until a manager opts in.

## Issuer and endpoints

The issuer is the platform's primary domain URL (`Platform#oidc_issuer`), so each platform of a multi-tenant app is a
separate issuer.

| Path | Serves |
|---|---|
| `/.well-known/openid-configuration` | provider metadata |
| `/.well-known/jwks.json` | public keys |
| `/api/oauth/authorize`, `/api/oauth/token`, `/api/oauth/revoke` | the existing Doorkeeper server |

Token issuing with ID tokens and userinfo are delivered by the next stage of the plan.

## Signing keys

`BetterTogether::OidcSigningKey` is scoped to a platform, with at most one `active` key. The first request for the key
set creates it. `BetterTogether::Oidc::SigningKeyMaintenanceJob` runs daily: it rotates an active key older than 90
days and retires a key 7 days after it was superseded, erasing its private half. A manager can rotate at any time from
**Signing keys**, or revoke every earlier key at once (`rotate!(platform, revoke: true)`) if one may have leaked.
The public half is stored apart from the encrypted private key, so a key that can no longer be decrypted can still be
replaced.

```mermaid
flowchart TD
    A[Daily job or a manager presses Rotate] --> B{Provider on for the platform?}
    B -- no --> Z[No new key]
    B -- yes --> C[Active key becomes retiring]
    C --> D[New active key]
    D --> E[Key set publishes both]
    C --> F{Superseded 7 days ago or more?}
    F -- no --> E
    F -- yes --> G[Key retired, private half erased]
    G --> H[Key set publishes only the newer key]
```

Diagrams: [model](../../diagrams/source/oidc_identity_provider_model_diagram.mmd),
[rotation](../../diagrams/source/oidc_signing_key_rotation_flow.mmd).

## Security

- The private key is encrypted at rest, filtered from logs and inspection, left out of serialisation and never
  included in seed or data exports.
- Keys belong to one platform; see the [identity access contract](../../reference/access_contracts/identity.md).
- The metadata and key set are public and contain nothing about people.
