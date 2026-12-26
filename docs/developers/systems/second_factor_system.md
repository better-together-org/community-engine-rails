# Second sign-in factor

A person may add a code app (TOTP) as a second factor, with ten backup codes. SMS is not offered.

This page covers storage and code checking. No screen asks for a factor yet, and nothing changes at sign-in.

## Storage

The account holds an encrypted secret and digests of the backup codes ([model](../../diagrams/source/second_factor_model_diagram.mmd)).
Without Active Record encryption keys, enrolment cannot start.

## Code checking

`BetterTogether::SecondFactorAccount` uses devise-two-factor's storage and checks, not its sign-in strategy. That
strategy covers password sign-in only, while outside providers, password reset, confirmation and remember-me also start
sessions. A later step asks for the factor on every one of them.

A code from the app works once. Each backup code works once. The factor is never serialized, and its parameters are
filtered from logs.
