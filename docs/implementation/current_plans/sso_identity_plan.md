# Single sign-on: Community Engine as identity provider

## Goal

One Community Engine (CE) account signs a person in to other CE apps and to connected services such as a code host or
file server. CE can already sign people in *from* an outside OpenID Connect provider. This work lets it *be* one.

## Stages

Each stage is a base branch with its own draft pull request to `main`. Later stages start from the earlier one.

| Stage | Delivers |
|---|---|
| Provider (this branch) | Signing keys and discovery, per-platform switch, authorize/token/userinfo, consent, logout, CE-to-CE sign-in |
| Second factor | Authenticator app and backup codes, enforced on every sign-in path, safeguarded reset |
| Connected services | Registry of service platform kinds, guided connect screen, API. Vendor gems add each service |

## Rules that hold everywhere

- Acting as a provider is **off for every platform** until a manager turns it on, and stays off without encryption keys.
- The issuer is the platform's primary domain URL. A client, key or token of one platform is refused by another.
- Only platform managers register a client that asks for `openid`, `email` or `profile`.
- A client for an outside service names a community; only its active members sign in through it.
- Signing keys are encrypted, never shown and never exported.
- Upgrading changes nothing until a platform opts in.

## Provider endpoints

| Endpoint | Path |
|---|---|
| Discovery | `/.well-known/openid-configuration` |
| Public keys | `/.well-known/jwks.json` |
| Authorize, token, userinfo, end session | under `/api/oauth/` |

Protocol support comes from `doorkeeper-openid_connect` on the Doorkeeper server CE already runs.

See [the acceptance criteria](sso_identity_acceptance_criteria.md) for stories and test coverage.
