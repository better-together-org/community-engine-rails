# Single sign-on: acceptance criteria and coverage

Each criterion needs a model, request, policy or job spec **and** a browser spec naming its id. None may be skipped.
The coverage column is filled in by the pull request that delivers the criterion.

| Id | As a | Criterion | Coverage |
|---|---|---|---|
| ID-1 | member | I sign in to a second CE app through my home app, with a consent page naming what is shared | `sign_in_flow_spec`, `consent_spec` (every locale and the redirect), `oidc_consent_spec`; CE-to-CE end to end follows in P5 |
| ID-2 | member | I am refused with a plain reason when I am not allowed | `sign_in_flow_spec`, `eligibility_spec`, `oidc_sign_in_refused_spec` |
| ID-3 | member | Signing out at the provider ends that session | `oidc/end_session_spec`, `sso/end_session_spec` |
| ID-4 | member | An existing account is never taken over by an unverified or untrusted email | |
| ST-1 | steward | I turn the provider on and add a client | `identity_provider_switch_spec`, `discovery_spec`, `oidc_end_session_spec` (app form) |
| ST-2 | steward | I limit a client to a community | `sign_in_flow_spec`, `eligibility_spec`, `oidc_end_session_spec` (app form) |
| ST-3 | steward | Removing someone stops new sign-ins at once and revokes their tokens | `sign_in_flow_spec`, membership model specs |
| ST-4 | steward | I rotate keys without signing anyone out | `oidc_signing_key_spec`, `signing_keys_spec`, `signing_key_maintenance_job_spec`, `identity_provider_switch_spec` |
| ST-5 | steward | I connect a service with guided steps | |
| MF-1 | member | I enrol with a code app using keyboard and screen reader | `second_factors_spec`, `sso/second_factor_spec` |
| MF-2 | member | Backup codes work once each | `second_factor_account_spec`, `second_factor_sign_in_spec`, `sso/second_factor_spec` |
| MF-3 | member | No sign-in path skips my second factor | `second_factor_sign_in_spec`, `sso/second_factor_spec` |
| MF-4 | member | If locked out, I get a safeguarded reset that I can cancel | |
| MF-5 | member | I am never asked for a phone number | |
| SV-1 | collaborator | I sign in to the code host and see only my repository | |
| SV-2 | collaborator | I sign in to the file server | |
| SV-3 | collaborator | Local logins keep working and are never silently linked | |
| AP-1 | integrator | The API obeys the same rules as the screens | |
| AP-3 | operator | Nothing crosses platforms | Partly (keys): `discovery_spec`, `oidc_signing_key_policy_spec`, identity access contract |
| AP-4 | operator | Upgrading changes nothing until switched on | Partly (discovery): `discovery_spec`, `identity_provider_switch_spec` |
| AL-1 | everyone | Every new or changed view passes axe (WCAG 2.1 A and AA) in en, es, fr and uk | Partly (signing keys): `identity_provider_switch_spec` |
