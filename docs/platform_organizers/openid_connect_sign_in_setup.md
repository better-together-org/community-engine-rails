# OpenID Connect Sign-In Setup

The `openid_connect` provider lets a platform offer sign-in through any standards-compliant OpenID Connect identity provider (Keycloak, Authentik, Zitadel, another Community Engine, and so on).

## Configure

1. In the identity provider, register a client with the redirect URI
   `https://<platform-domain>/users/auth/openid_connect/callback` for every platform domain that will use it.
2. In the host dashboard: Platforms, the platform, Sign-in providers, Add provider. Choose **OpenID Connect**, enter the **Issuer URL** (https only; the provider's `/.well-known/openid-configuration` is read from it), the client id and secret, and tick the domains it may serve.

There is no environment-variable fallback for this provider. A platform can have several OpenID Connect configurations, one per issuer: adding the same issuer twice is refused (the URL is normalised first, so `https://IDP.example.org/` and `https://idp.example.org` are the same issuer). The issuer cannot be changed after the configuration is created, because people's identities are tied to it; delete the configuration and add a new one instead.

Each configuration has an optional **Button label** (default: the issuer host). A domain that allows several issuers shows one sign-in button per issuer, and Settings > Integrations lets a person connect each issuer separately.

## Behaviour

- Authorization code flow with PKCE; scopes `openid email profile` (editable per row).
- Domain scoping and per-platform identities work as for every other provider.
- An identity is the issuer plus the provider's `sub`, per platform. Two issuers that happen to issue the same `sub` are different identities.
- Which issuer a sign-in uses is chosen when the person clicks its button and remembered for that callback only. A request or callback that does not name an issuer the domain allows is refused when the domain has more than one issuer.
- An existing account is linked only when the configuration ticks **Trust this issuer's verified emails** (off by default) and the provider asserts `email_verified` for the address. Only tick it for identity providers that verify email addresses: they decide which addresses count as verified. Otherwise no link is made and new accounts require email confirmation.
- The issuer is validated at save time (https, no private or reserved addresses).
- An operator can admit a private issuer, such as a staging one, by listing its exact host name in
  `BETTER_TOGETHER_OIDC_PRIVATE_ISSUER_HOSTS` (comma or space separated; empty by default). The list applies to every
  platform on the server, so list only hosts that all their managers may use. A listed host is reached over https on
  port 443 only, each use is logged, and link-local and cloud metadata addresses stay refused.

## Offering sign-in to another app

1. Turn the identity provider on for the platform.
2. As a platform manager, register an application (Settings, Applications) with the scopes `openid email profile` and the
   other app's redirect address.
3. Under **Signing people in**, choose **Who can sign in**. Limit any service run by others to a community, so that only
   its active members can sign in. Add the addresses the app may send people to after sign-out.
4. Copy the issuer, client ID and client secret from the application's page into the other app. The secret is shown
   only once, right after the application is created; if it is lost, delete the application and register it again.

The first time someone signs in they are shown what will be shared and can refuse.

## Sign-in pages and the content security policy

Pages on a domain allow forms to follow on to each provider offered there (the issuer, for OpenID Connect). After
adding a provider, wait a minute and then reload the page before trying its button. A provider whose authorization screen is on a different address
from its issuer is blocked by the browser.
