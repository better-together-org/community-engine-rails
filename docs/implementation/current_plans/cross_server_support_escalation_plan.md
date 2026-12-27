# Support escalation between separately installed platforms

Status: proposed follow-on to the [support hub plan](support_hub_plan.md). Not approved, not started.
Starts only after the support hub (S1 to S7) is merged.

## What it adds

The support hub lets a hosted platform's steward ask the operator for help, or escalate a member's request, when both platforms live in the same database. This plan adds the same thing when the operator runs on a different server.

The steward's experience is the same: ask the operator, or escalate and choose what to include. What differs is that content leaves their server, delivery can fail or be delayed, and either side can end the arrangement.

One step only, as today: hosted steward to operator. The operator cannot pass the request further.

## What exists today

| Piece | State |
|---|---|
| `PlatformAssociation` | Already allows a remote operator (`transport: http`) and a `support` scope. The support recipient rule only looks at same-database edges. |
| `PlatformConnection` | Directed link between two platforms with per-connection OAuth client credentials, short-lived tokens and named scopes. |
| `FederationScopeAuthorizer` | Lets a feature register its own scope rules. |
| HTTP transport | Refuses private addresses, honours rate limits, retries a rejected token once. It only **pulls** content; nothing sends records to another server. |
| `SupportRequest` | Already separates the platform a request came from and the platform that answers it, and an escalation is already a separate linked request holding only chosen content. |
| Pairing two servers | **Missing.** Connection and association rows are created on one server only; nothing exchanges credentials or carries approval or removal to the other side. |
| Sending-side addressing | **Missing.** The recipient rule only follows same-database links, and creating a request always recomputes the recipient. |

## Decisions proposed

| Question | Proposal | Why |
|---|---|---|
| Who opens connections? | The hosted platform makes every call: it sends requests and replies, and checks for answers on a schedule. | One set of credentials in one direction. The operator never needs to reach into the hosted platform, which may be behind a firewall. |
| What must be true to send? | An active connection **and** an active association with the `support` scope, each switched on by that side's administrators. | Neither side can start sharing alone. |
| What identifies people? | The steward's display name only. No member name, email or account id unless the steward types it in. No cross-server accounts. | Members did not choose to deal with the other server. |
| Files? | Not sent in the first version. | Avoids carrying unscanned content between servers. |
| Notifications of answers? | From the scheduled check, every 5 minutes by default. | No inbound endpoint on the hosted side. |
| Internal notes and history? | Never sent, either way. | Same rule as the hub. |
| How are two servers paired? | The operator's administrator creates a one-time pairing code for one address. The hosted administrator enters it; the servers exchange credentials over HTTPS and each records the other platform, the connection and the association. Either side ends it locally at once and tells the other when it can. | Nothing else creates matching records and credentials on both sides. |

## Stories and acceptance criteria

| Who | Id | Criterion |
|---|---|---|
| Hosted steward | FED-H1 | Asks a remote operator for help from the hub |
| | FED-H2 | Before escalating, sees exactly what will leave the server and to which address, and confirms |
| | FED-H3 | Sees whether it is waiting to send, delivered, or could not be delivered, and can retry or withdraw. Once a send has been tried, withdrawing is shown as done only after the operator confirms the request is cancelled or never arrived |
| | FED-H4 | Reads and answers the operator's replies on their own platform |
| Member | FED-M1 | Is told their request was escalated to the operator, and when it is resolved; nothing about them is sent unless the steward included it |
| Operator | FED-O1 | Sees remote requests in the same queue, clearly marked with the platform and server they came from |
| | FED-O2 | Replies, adds internal notes and changes status as for any request |
| Both | FED-A1 | Either side's administrators can switch it off; nothing more is sent from that moment, and open requests say so |
| | FED-X1 | A request, and each message, is stored once however many times it is retried or re-read |
| | FED-X2 | A platform can read and change only the requests it sent |
| | FED-X3 | All views work at 430 px and by keyboard, pass axe, in en, es, fr, uk, and are within 3 clicks |

## How it works

```mermaid
sequenceDiagram
  participant S as Hosted steward
  participant H as Hosted server
  participant O as Operator server
  participant T as Operator staff
  S->>H: Escalate, choose content, confirm
  H->>H: Save linked request, queue delivery
  H->>O: Ask for a token (support scope)
  O-->>H: Token, or refusal
  H->>O: Send request with a unique id
  O-->>H: Accepted (same answer if already received)
  O->>T: Appears in the queue
  T->>O: Reply or change status
  H->>O: Anything new since last time?
  O-->>H: Replies and status
  H->>S: Notification
```

```mermaid
stateDiagram-v2
  [*] --> waiting: queued
  waiting --> delivered: accepted
  waiting --> waiting: server unreachable, try later
  waiting --> failed: refused, or gave up after 3 days
  failed --> waiting: steward retries
  waiting --> withdrawn: steward withdraws before any attempt
  waiting --> cancelling: steward withdraws after an attempt
  failed --> withdrawn: steward withdraws after a refusal
  cancelling --> withdrawn: operator confirms
  waiting --> ended: connection switched off
  failed --> ended: connection switched off
  delivered --> ended: connection switched off
```

## Data

- On each side the request is an ordinary `SupportRequest`. The other platform is the existing remote `Platform` record, as origin on the operator side and as recipient on the hosted side.
- New: the other server's id for the request (unique per connection), the delivery state, the last sync position, and an outgoing queue holding what has not yet been accepted.
- A new source value, `federated`, for requests that arrive this way. They have no local requester.
- Every message has an id made by the side that wrote it, unique per connection, so a resent or re-read message is stored once.
- A message from the other server keeps its author's display name, encrypted. Operator replies carry the staff member's display name, or the platform's name if the operator prefers.
- The outgoing queue is encrypted like message bodies.

### How the hosted side addresses a remote operator

- The recipient rule also follows a paired connection with the `support` scope, so a separately installed platform has an operator and "Escalate" is offered.
- For such a request the recipient is the remote platform record chosen by that rule; creating it does not reset the recipient to the local platform.

### How a received request is created

The hub's ordinary create path cannot hold a federated request: it needs a requester or a guest address, and it works out the recipient from the requester, which for no requester is the origin platform. Receiving therefore has its own path:

- A dedicated intake service, used only by the federation endpoint. No form, API resource or email route can set `source: federated`.
- A requester and a guest address are not required when the source is `federated`, and only then.
- The recipient is the local platform that owns the authenticated connection. The origin is the connected platform. Neither is read from the request body, and the automatic recipient rule does not run for this source.
- Nothing is emailed to anyone on the other server. Replies are collected by its scheduled check.

## Access rules

| Who | May |
|---|---|
| Hosted support staff | Send, read, reply to and close what their platform sent |
| The member whose request was escalated | See that it was escalated and its state, on their own request. Never the operator thread. |
| Operator support staff | Act on requests addressed to their platform |
| The calling server | Create, add to, close, reopen, cancel, remove a name from and read updates for its own requests only, with a token carrying the support scope |
| Anyone else | Nothing |

`config/access_contracts/support.yml` gains a persona for a calling server, with probes for each denial, including a second connected platform trying to read the first one's requests.

## Risks and how they are handled

| Risk | Handling |
|---|---|
| Personal data sent without the person expecting it | Preview and confirmation; nothing copied by default; member is told |
| A connected server floods the queue | Rate limit and daily cap per connection; an operator can switch one connection off |
| Hostile content from the other server | Plain text only, length limits, no files, never rendered as markup, content screening before staff see it |
| Stolen or stale credentials | Short tokens; rights re-checked on every call, not only when the token is issued |
| Server down for days | Visible delivery state, backoff, give up after 3 days with a notice |
| Versions differ between servers | The operator states which protocol version it accepts; the hosted side explains when it cannot send |

## Delivery order

Each part is its own reviewed PR, with specs, screenshots and diagrams, and is reviewed before the next starts.

1. **Pairing and permission to share:** the pairing code and credential exchange, support scope on connections, the two-sided switch, removal carried to the other side, settings screens, access contract. No support content is sent yet.
2. **Receiving:** operator endpoints, source value, duplicate protection, queue marking.
3. **Sending:** remote operator in the recipient rule, outgoing queue, delivery job, preview and confirmation, delivery states and cancel.
4. **Answers back:** scheduled check, replies and status, notifications, member updates.
5. **Endings and failure:** switching off, platform removal, retention, data export and deletion.
6. **Proof:** two separate servers running in Docker, the full story set in a browser, and a security review. The transport refuses private addresses, so this step adds an allowance for the named test peers that works only in development and test.

## Not included

Files; signing in across servers; more than one step up; operators opening requests on a hosted platform; anything for servers that are not running Community Engine; remote access or impersonation.

## To decide before starting

| Question | Default if unanswered |
|---|---|
| Should a member have to agree before their words are included in an escalation? | No, but they are told, and the steward sees a reminder |
| How long does the operator keep a remote request after the arrangement ends? | Kept, closed and read only, until the operator removes the platform |
| Should deleting an account remove text already sent to the operator? | While connected, a name removal request is sent and the thread stays. After the arrangement ends nothing can be sent, so the person is told the operator holds a copy and whom to ask |
| Send small image attachments? | No |
