# Second sign-in factor

A person may add a code app (TOTP) as a second factor, with ten backup codes. SMS is not offered.

A person manages their factor at `settings/second-factor`. No sign-in step asks for it yet.

Changing the factor needs a sign-in from the last ten minutes, or the password. The policy lets a person act on their
own account only ([access contract](../../reference/access_contracts/identity.md)).

## Storage

The account holds an encrypted secret and digests of the backup codes ([model](../../diagrams/source/second_factor_model_diagram.mmd)).
Without Active Record encryption keys, enrolment cannot start.

## Code checking

`BetterTogether::SecondFactorAccount` uses devise-two-factor's storage and checks, not its sign-in strategy. That
strategy covers password sign-in only, while outside providers, password reset, confirmation and remember-me also start
sessions. A later step asks for the factor on every one of them.

A code from the app works once. Each backup code works once. The factor is never serialized, and its parameters are
filtered from logs.
