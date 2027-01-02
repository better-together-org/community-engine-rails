# Replace direct visits with navigation

## Why

A spec that jumps to a URL passes even when no one can reach that view. Starting at the home page and clicking
visible links makes a missing or wrongly hidden link fail the spec. New direct visits are already blocked by
`spec/lint/better_together/direct_visit_contract_spec.rb`; this plan removes the existing ones.

## What is there: 561 calls in 195 files

Every call is listed in [direct_visit_inventory.md](direct_visit_inventory.md).

| Category | Calls | Files | Replacement |
|---|---|---|---|
| A shared helper | 9 | 7 | Convert first. Sign in from the header link; open conversations from the header icon. |
| C sign in and registration | 16 | 11 | Start at home and click Sign In or Sign Up. |
| D first-run setup | 11 | 3 | Start at home and follow the redirect into the wizard; click between steps. |
| E looks like an access refusal | 31 | 11 | Journey asserts no link is offered; a request spec asserts the direct request is refused. |
| F create and edit forms | 118 | 64 | Reach the list or record by navigation, then click New or Edit. |
| G page by slug | 50 | 23 | Give the page a navigation item in the setup and click it. |
| H list and dashboard views | 125 | 72 | Click the header or host dashboard link. |
| I record and single views | 133 | 73 | Open the list, then click the record. |
| J literal or built URL | 68 | 19 | Replace with the clicks that lead there; query strings become filter or sort controls. |

| Area | Calls |
|---|---|
| `spec/docs_screenshots/better_together` | 272 |
| `spec/features/better_together` | 164 |
| `spec/features` | 30 |
| `spec/features/events` | 26 |
| `spec/acceptance_criteria` | 18 |
| `spec/system/better_together` | 11 |
| `spec/support/better_together` | 7 |
| `spec/features/uploads` | 6 |
| `spec/features/joatu` | 5 |
| `spec/features/notifications` | 5 |
| `spec/features/agreements` | 3 |
| `spec/features/stimulus` | 3 |
| `spec/system` | 3 |
| `spec/features/conversations` | 2 |
| `spec/features/invitations` | 2 |
| other areas | 4 |

## Order of work

1. Shared helpers. Nine calls, and about 145 browser spec files sign in or navigate through them.
2. One navigation helper per destination (header, host dashboard, community tabs), so specs share the click paths.
3. Categories C, H and I, one pull request per area, largest areas first.
4. Categories F and G.
5. Category E: move the refusal to a request spec and assert the link is absent.
6. Categories D and J.

Each pull request converts one area, lowers the counts in `direct_visit_baseline.yml` and runs the specs it touched.

## When no link leads there

Do not add a visit or raise a count. Record the view, who should reach it and from where. If the link is missing or
hidden from someone who should see it, fix the view in the same pull request. If a new access rule or a product
choice is needed, ask a maintainer. Some views may be meant to have no link; list each one here with the reason.

## Open feature branches

Their specs are not in the inventory, and they will fail the contract once it reaches `main`. Added calls measured
on 2027-01-02 (pattern match, approximate):

| Pull request | Added direct visits |
|---|---|
| #2428 | 202 |
| #2549 | 102 |
| #2501 | 84 |
| #2586 | 81 |
| #2565 | 65 |
| #2502 | 37 |
| #2513 | 35 |
| #2638 | 26 |
| #2575 | 23 |
| #2606 | 22 |
| #2567 | 20 |
| #2631 | 9 |
| #2574 | 8 |

Convert each branch before it merges. Adding its files to the baseline instead is possible, and would leave those
views unproven.

## Done when

- The baseline holds only visits listed here as deliberate, each with a reason.
- Every view a converted spec covers is reached from the home page or host dashboard.
- Each missing link found is fixed or recorded with its stakeholder and decision.
