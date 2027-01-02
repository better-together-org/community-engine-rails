# Stakeholder journeys

Any change to what a user sees, does or may access comes with acceptance criteria and journey specs that show each
stakeholder can find the feature, use it accessibly and get nothing they should not.

## Criteria, before code

Number each one (`AC-F1`) with the stakeholder, story, start page, what they click and one observable outcome.
Include the empty state, a validation error and the way back. Add an access table of roles (signed out, outsider,
member, organizer, platform manager, another platform's manager) by action: allowed or refused. It must match the
access contract. An unknown cell is a question, not a guess.

## Journey specs

`spec/journeys/<feature>_spec.rb`, tagged `:journey, :js, :no_auth`, one example per criterion, named with its id.

- Sign in explicitly and assert the name in the header.
- Start at the home page or dashboard and click visible navigation only.
- Use hard assertions on stored or visible results. No collected soft checks or fallbacks for a missing control.
- For every refused cell: no link or control is offered, the direct request is refused (request spec), and no
  protected content, counts, names or order shows anywhere.
- Run axe on the whole page (WCAG 2.0 and 2.1, A and AA) in each state. Complete one criterion by keyboard alone and
  one at 360 px with no sideways scroll.
- No screenshots or theme and locale sweeps; those belong in `spec/docs_screenshots`.
- Aim for under 60 seconds each: seed records directly and drive only the path the criterion is about.

A view that cannot be reached by clicking, or a failing criterion, is a finding about the product. Do not work
around it.

## How CI runs them

The `journey` suite runs `spec/journeys` with one worker. The `other` and `browser` suites leave those files out.
There are no retries, and each example has a 120 second limit.

`spec/lint/better_together/journey_specs_contract_spec.rb` fails if a journey file:

- has a top-level `describe` or `feature` without `:journey`;
- uses `sleep`, `skip`, `pending`, `xit` (or another `x` form), `save_screenshot` or `rescue`;
- calls `visit` with anything other than these forms:
  - `visit better_together.home_page_path(...)`
  - `visit better_together.host_dashboard_path(...)`
  - `visit email_link...(mail)`, a method (name starting `email_link`) that reads the link from a captured email.

## All browser specs

The click-only rule applies to every new browser spec, not just journeys. Start at the home page or host
dashboard and click visible links; do not `visit` a deep link. A view that no visible link reaches is a fault in
the product. Check that a direct request is refused with a request spec.

Direct visits written before this rule are counted per file in
`spec/lint/better_together/direct_visit_baseline.yml`, and `direct_visit_contract_spec.rb` fails when a count
goes up. Lower a count when you replace a visit with clicks. Do not raise one.
