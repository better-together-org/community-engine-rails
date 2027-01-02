# Second sign-in factor

A person may add a code app (TOTP) as a second factor, with ten backup codes. SMS is not offered.

A person manages their factor at `settings/second-factor`. Once it is on, every way of signing in asks for it.

Changing the factor needs a sign-in from the last ten minutes, or the password. The policy lets a person act on their
own account only ([access contract](../../reference/access_contracts/identity.md)).

## Storage

The account holds an encrypted secret and digests of the backup codes ([model](../../diagrams/source/second_factor_model_diagram.mmd)).
Without Active Record encryption keys, enrolment cannot start.

## Code checking

`BetterTogether::SecondFactorAccount` uses devise-two-factor's storage and checks, not its sign-in strategy. That
strategy covers password sign-in only, while outside providers and password reset also start sessions.

A code from the app works once. Each backup code works once. The factor is never serialized, and its parameters are
filtered from logs.

## Signing in

`BetterTogether::SecondFactorGate` runs on every Warden sign-in
([flow](../../diagrams/source/second_factor_sign_in_flow.mmd)). Someone with a factor is signed out again at once, the
sign-in is held for five minutes and the code page at `users/second-factor` finishes it.

- Not asked again: a token already issued, a restored "remember me" (turning the factor on cancels older cookies), and
  a browser that has given the code, including through a password change.
- The API sign-in takes `user[otp_attempt]` and answers 401 with `code: second_factor_required` without a good one.
- Ten tries per account in fifteen minutes, shared by the page and the API. The count lives in `Rails.cache`, so an
  app whose cache is a null store or is down does not limit tries.

Limits for now: sessions and API tokens that already exist when the factor is turned on stay valid until they end
(tokens last an hour).

## How a person signed in

The session records its methods (`pwd`, `otp`, `mfa`) and each authorization code and token keeps them, so the ID
token carries `amr` and `acr` (`mfa` or `single`). Nothing is claimed for a sign-in whose method is not known for
certain, such as a restored "remember me".

A host platform manager may mark an OpenID Connect issuer to **trust its second sign-in step**. When that issuer's ID
token lists `mfa` in `amr`, the local factor is not asked for. It is off by default.

## Requiring it of managers

Each platform has a **Require two-step sign-in for platform managers** setting, off by default. When it is on,
someone who manages that platform (or the host platform, when the host requires it) and has no factor is sent to set
one up:

- every screen redirects to the two-step settings page (sign-in pages excepted);
- the API answers `403` with `second_factor_enrolment_required`;
- MCP tools and resources treat them as a guest;
- approving another app is held until then, and a silent request is answered `interaction_required`;
- the background-jobs routes do not match.

A sign-in where a trusted provider already asked for a second step counts. Nothing is enforced where encryption keys
are missing, since no factor could be stored. Tokens issued to other apps before the switch was turned on stay valid
until they expire.

## Lost-factor reset

Someone who has lost both the code app and the backup codes is helped by a manager of a platform they belong to, from
that platform's settings (**Help someone who has lost their second step**).

Safeguards:

- never for the manager's own account;
- only for an active member of the platform who has a factor on. One error covers every other case;
- accounts are shared between platforms, so only a host platform manager can reset someone who manages a platform;
- the manager records how identity was checked;
- the person is emailed a link that cancels the reset without signing in (opening it changes nothing), for as long as
  the reset is waiting;
- giving a good code from the factor, or changing the password (also by emailed reset), cancels a waiting reset;
- nothing happens for 72 hours, and a lost background job leaves the factor on;
- the reset cancels itself if the person turns the factor off or sets one up again, or the requester stops being a
  manager;
- requests are never edited or removed by hand, so they are the audit trail.

```mermaid
<!-- source: docs/diagrams/source/second_factor_reset_flow.mmd -->
flowchart TD
  A[Manager enters email and identity check] --> B{Eligible?}
  B -- no --> C[One plain refusal]
  B -- yes --> D[Request waits 72 hours, person emailed]
  D --> E{Cancelled by the person or a manager?}
  E -- yes --> F[Factor stays on]
  E -- no --> G{Still locked out, requester still a manager?}
  G -- no --> F
  G -- yes --> H[Factor turned off, remembered browsers forgotten, person emailed]
```

Diagrams: [flow](../../diagrams/exports/png/second_factor_reset_flow.png),
[model](../../diagrams/exports/png/second_factor_reset_model.png).
