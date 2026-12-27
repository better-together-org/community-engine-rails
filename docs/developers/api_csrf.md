# CSRF tokens and API clients

Scripts, mobile apps and other API clients hold no CSRF token. This page says which authentication and OAuth
application requests they can make without one, and why that is safe.

## Actors

- **API client**: a program that sends JSON, or a `Bearer` header, and keeps no session.
- **Browser on the platform**: sends the CSRF token from the page. Nothing changes for it.
- **Page on another site**: may try to make a signed-in person's browser send a request. It must stay refused.

## Which requests are tokenless

| Request | Without a CSRF token |
|---|---|
| `POST /api/auth/sign-up` | With a JSON or JSON:API body |
| `POST /api/auth/confirmation` | With a JSON or JSON:API body |
| `POST`, `PATCH`, `PUT /api/auth/password` | With a JSON or JSON:API body |
| `POST`, `PATCH`, `PUT`, `DELETE /api/oauth_applications` | With an `Authorization: Bearer` header carrying a sign-in token |

Any other request to these controllers still needs the token and is refused with `422` without it. Sign-in,
sign-out and `/api/v1` have their own rules and are not covered here.

## Why this is safe

- A page on another site can post a form, but a form cannot send a JSON content type. Sending one from a script
  needs a CORS preflight, which only the origins in `ALLOWED_ORIGINS` pass.
- A page on another site cannot set an `Authorization` header without the same preflight.
- A tokenless request runs with an empty session and no cookies, so it cannot act with a browser's sign-in.

## Flow

![Tokenless request flow](../diagrams/exports/png/api_csrf_tokenless_flow.png)

Source: [`api_csrf_tokenless_flow.mmd`](../diagrams/source/api_csrf_tokenless_flow.mmd)

## For contributors

`BetterTogether::Api::TokenlessRequests` holds the rule. A controller opts in per action with
`accepts_json_without_csrf`, or for the whole controller with `accepts_bearer_without_csrf`. Use the first only
for actions that anyone may call without signing in, and the second only where the header is the sole way to
sign in. Cover a new opt-in with CSRF protection switched on, as
`spec/requests/better_together/api/auth/client_access_spec.rb` does.

## Troubleshooting

`422` on one of these requests means the body was not sent as JSON, or the `Bearer` header is missing.
