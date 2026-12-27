# Support hub

Requests for help, from a person to their platform's support staff and from a hosted platform to its
operator. Plan: [`support_hub_plan.md`](../implementation/current_plans/support_hub_plan.md). Access rules:
[`config/access_contracts/support.yml`](../../config/access_contracts/support.yml) and its
[generated reference](../reference/access_contracts/support.md).

## Upgrading an installation

1. Run migrations and the RBAC seed (`manage_platform_support` is new).
2. Run `rake better_together:support:install_navigation` to add the footer and host sidebar links. It only adds
   what is missing, so it keeps what stewards renamed, moved or hid.
3. To receive mail, deliver `support@` for each platform domain to the application.

## API

Same policies as the pages; a request the caller may not see answers 404. Staff reads are recorded as `viewed`.
Files are not sent or received, and status changes stay on the pages. Lists of requests are 25 per page
(`page[number]`). Credentials bound to one community cannot open or read requests. The calls are also in the
generated `swagger/v1/swagger.yaml`.

| Call | Does |
|---|---|
| `GET /api/v1/support_requests` | Requests the caller may see |
| `POST /api/v1/support_requests` | Opens one (`subject`, `category`, `body`) |
| `GET /api/v1/support_requests/:id` | One request |
| `GET`, `POST /api/v1/support_requests/:id/messages` | Thread; reply, or `kind: internal_note` for staff |
| `GET /api/v1/support_requests/:id/events` | History, for the staff who answer |

## Seeds

Requests, messages (with their files) and history are written only by the operator's full platform export, never
by an export made for a viewer. Only requests the platform answers itself are carried: what a hosted platform asked
of its operator stays behind. Planting them notifies nobody.

## Evidence

| Criterion | Spec |
|---|---|
| SUP-M1 to M3, S3 | `spec/requests/better_together/support_requests_spec.rb` |
| SUP-S1, S2 | `spec/requests/better_together/support_queue_spec.rb` |
| SUP-P1 to P3 | `spec/requests/better_together/support_public_requests_spec.rb` |
| SUP-E1 to E3 | `spec/mailboxes/better_together/inbound_email_routing_service_support_spec.rb` |
| SUP-H1 to H3, O1 | `spec/requests/better_together/support_escalations_spec.rb` |
| SUP-X1, X2 (three clicks, 430 px, axe) | `spec/features/support/support_navigation_spec.rb` |
| SUP-X3 | `spec/policies/better_together/support_*_policy_spec.rb`, `spec/requests/better_together/api/v1/support_requests_api_spec.rb`, `spec/access_contract` |

Keyboard use is covered only in part: the pages use native links, buttons and form controls, and the navigation
spec activates one by keyboard. The 430 px and axe checks run on the pages that spec visits, in English.

| View | Screenshot in `docs/screenshots/{desktop,mobile}` |
|---|---|
| Help page, sign-in help | `support_help_page`, `support_sign_in_help` |
| New request, my requests, thread | `support_new_request`, `support_my_requests`, `support_request_thread` |
| Public form and guest pages | `support_public_form`, `support_public_sent`, `support_guest_confirm`, `support_guest_thread`, `support_guest_expired` |
| Queue and staff view | `support_queue`, `support_queue_empty`, `support_queue_request`, `support_queue_manage` |
| Asking the operator | `support_escalation_button`, `support_escalation_form`, `support_queue_operator`, `support_queue_no_operator`, `support_escalation_member` |
| Footer and host sidebar links | `support_footer_link`, `support_host_sidebar_link` |

| Workflow | Diagram in `docs/diagrams/source` |
|---|---|
| Member, public, email | `support_member_process`, `support_public_process`, `support_email_flow` |
| Steward, escalation, operator | `support_steward_process`, `support_escalation_flow`, `support_operator_process` |
| Who receives a request, access | `support_recipient_flow`, `support_access_flow`, `access_contract_support_*` |
| Data model | `support_requests_erd` |
