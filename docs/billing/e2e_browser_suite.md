# Billing end-to-end browser suite

`spec/e2e/billing/` walks billing the way people use it: a member buys, a steward settles, the member sees the
result. The specs read and change nothing except through screens, so the same files run against the local test app
and against a live test app.

## Local (the default, and what CI runs)

    bin/dc-run bundle exec prspec spec/e2e

Data comes from factories. The specs run with the other billing browser specs in CI.

## A live test app

    bin/dc-run bash -c 'E2E_TARGET_URL=https://test.communityengine.app E2E_ACCOUNTS_FILE=tmp/e2e_accounts.json \
      WORKERS=1 bundle exec prspec spec/e2e'

- The host must be listed in `spec/e2e/targets.yml`, over https. Only test or staging apps with no production data
  and no real payments belong there. Adding one, for example `test.nlvenues.com`, is a reviewed change that also
  names the plans and the extra to use.
- The accounts file is never committed (`tmp/` is ignored). Every address must be in a domain we receive mail for:

      { "steward": { "email": "...", "password": "..." },
        "buyers":  [ { "email": "...", "password": "...", "name": "..." } ] }

  One `"member": {...}` in place of `buyers` is enough for the page checks.

- Each purchase needs a member who has not bought the plan, so list one buyer per example that signs a member in.
  Examples are skipped by nobody: with too few buyers they fail with `no unused buyer left`.
- The app sends real mail. Clear it afterwards (in management-tool: `scripts/ce_test_mail_cleanup.py --target <t> --
  <command>`).
- The app needs cash, cheque and e-Transfer switched on, the plans and extra named in `targets.yml`, and its own
  job workers running.
- Rate limiting applies. Exempt the machine that runs the suite for the run, then remove the exemption.

## Not covered yet

Card payments, card renewals and refunds. Card flows need the Stripe extension gem.
