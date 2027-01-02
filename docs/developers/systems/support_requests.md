# Support requests

How help requests are stored and who may read them. Screens, email and escalation arrive in later changes (see the [support hub plan](../../implementation/current_plans/support_hub_plan.md)).

## Records

`SupportRequest` holds the subject, category and status. Its thread is a set of `SupportMessage` records (replies, internal notes, system entries), and `SupportEvent` is an append-only history holding ids only. Subject, body, guest name and guest address are encrypted.

[Entity diagram](../../diagrams/source/support_requests_erd.mmd) ([PNG](../../diagrams/exports/png/support_requests_erd.png))

## Who answers

`Support::RecipientResolver` computes the recipient platform; no form chooses it.

[Recipient rule](../../diagrams/source/support_recipient_flow.mmd) ([PNG](../../diagrams/exports/png/support_recipient_flow.png))

## Who may read

The permission is `manage_platform_support`, granted to platform steward, platform manager and tech support. Staff see nothing until a request is confirmed, the operator sees only what is addressed to it, and nobody can delete a request.

[Access flow](../../diagrams/source/support_access_flow.mmd) ([PNG](../../diagrams/exports/png/support_access_flow.png)) and the [access contract](../../../config/access_contracts/support.yml).

## Upgrading

Run the migrations, then the RBAC seed so existing platforms get the new permission.

Deleting an operator platform is refused while hosted platforms still have requests addressed to it. Purging a person removes their own requests; their work on other requests stays, without their name.
