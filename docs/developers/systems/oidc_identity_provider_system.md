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
| `/api/oauth/userinfo` | claims about the person a token was issued for |
| `/api/oauth/end_session` | signs the person out after they confirm |

## Signing in

A client that asks for `openid`, `email` or `profile` receives an ID token signed with its platform's key. Claims:
`sub` (the user id), `email`, `email_verified`, `name` and `preferred_username`, plus `nonce` and `auth_time` in the
token. When the sign-in method is known, the token also carries `amr` (`pwd`, `otp`, `mfa`) and `acr` (`mfa` or
`single`); both are omitted otherwise (see `second_factor_system.md`). Only a platform manager may register a client with these scopes, and never for a robot.

`BetterTogether::Oidc::Eligibility` is the one rule, applied at authorize, at the token endpoint and at userinfo:

| Refused when | Reason shown |
|---|---|
| the platform is not a provider | `provider_off` |
| the client belongs to another platform | `wrong_platform` |
| the account has no profile, is unconfirmed or is locked | `no_account`, `unconfirmed`, `locked` |
| the platform membership is suspended | `suspended` |
| required agreements are outstanding | sent to accept them, then back |
| the client is limited to a community the person is not an active member of | `not_a_member` |

A membership that ends, is suspended or is deleted withdraws the codes and tokens it allowed. A platform role is not
what admits someone to a client with no community limit, so removing one withdraws tokens but the account can sign in
again; suspend the membership, or limit the client to a community, to keep someone out. The OAuth endpoints are
limited to 120 requests a minute per address.

```mermaid
sequenceDiagram
    participant App
    participant Person
    participant CE as CE platform
    App->>CE: authorize (scope openid, PKCE, nonce)
    CE->>Person: sign in, if needed
    CE->>CE: may this person use this app?
    alt no
        CE->>Person: refusal page with the reason
    else yes
        CE->>Person: consent
        CE->>App: authorization code
        App->>CE: token (code, verifier)
        CE->>CE: check again
        CE->>App: access token and signed ID token
        App->>CE: userinfo
        CE->>App: claims
    end
```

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
[rotation](../../diagrams/source/oidc_signing_key_rotation_flow.mmd),
[sign-in](../../diagrams/source/oidc_authorization_code_flow.mmd).

## Security

- The private key is encrypted at rest, filtered from logs and inspection, left out of serialisation and never
  included in seed or data exports.
- Keys belong to one platform; see the [identity access contract](../../reference/access_contracts/identity.md).
- The metadata and key set are public and contain nothing about people.

## Sign-in time and the browser policy

- `auth_time` is the sign-in time of the session that approved the request. It is stored with the code and copied to
  each token, including refreshed ones. API token sign-ins and remember-me restores do not count as a sign-in.
- CE enforces `form-action 'self'`. Pages whose form leads to an authorize request also allow that client's
  registered redirect origin (`Oidc::FormAction`). A host app that replaces CE's content security policy must keep
  this source, or browsers will block the return to the other app.

## Consent

A request for `openid`, `email` or `profile` asks the person first, whoever registered the app. A trusted app (a host
platform app owned by one of its managers) skips the question only when it asks for none of those. The page uses CE's styling with no navigation
(`layouts/better_together/consent`), names the app, the account signed in, the values that will be shared, any community
limit and the address the person will be sent to. "Use a different account" repeats the request with `prompt=login`.

## Signing out

`/api/oauth/end_session` follows OpenID Connect RP-Initiated Logout.

```mermaid
sequenceDiagram
    participant App
    participant Browser
    participant Provider
    App->>Browser: send to end_session (id_token_hint or client_id, post_logout_redirect_uri, state)
    Browser->>Provider: GET (a POST is first redirected to the same GET)
    Provider-->>Browser: ask the person to confirm
    Browser->>Provider: DELETE with the CSRF token
    Provider->>Provider: withdraw this app's codes and tokens, end the session
    alt address registered for the app
        Provider-->>Browser: redirect there with state
    else
        Provider-->>Browser: signed-out page
    end
```

- Nothing changes on a GET: a link from elsewhere cannot sign a person out.
- The app is identified by an ID token this platform signed (it may have expired) or by `client_id`; if both are sent
  they must agree. It must be a sign-in client of the platform serving the request.
- The person is only sent to an address registered on that client, matched exactly.
- Only the asking app's codes and tokens are withdrawn. Other apps keep their own sessions: CE does not yet send
  back-channel logout.

