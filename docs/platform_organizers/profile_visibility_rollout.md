# Rolling out profile visibility

Members choose who sees their profile. Both controls are off by default and set per platform under platform feature rollout.

| Gate | What it turns on |
|---|---|
| `profile_visibility` | Members choose Private or Community in Settings, Privacy |
| `public_profiles` | Public becomes a choice, and people who are not signed-in members see pseudonyms unless a person is public, chose to be named or is credited |

![Rollout steps](../diagrams/exports/png/profile_visibility_rollout_process.png)

Source: [`profile_visibility_rollout_process.mmd`](../diagrams/source/profile_visibility_rollout_process.mmd)

## Before you start

1. Upgrade and run migrations with both gates off. Nothing changes for anyone.
2. Run the report. It only reads, and names no one:

   ```bash
   bin/rails better_together:profile_visibility:report
   ```

   It counts each platform's members by visibility, naming choice, credit opt-out and whether an account is confirmed.

## Turn on in this order

1. `profile_visibility` on a staging platform. Check the settings screen, then turn it on for each platform.
2. `public_profiles` only after you have seen it on staging. It changes what signed-out visitors see on every post, comment, event and offer: people who have not chosen to be named appear under a pseudonym. Tell members first.

## What taking a choice back does

A change applies from the next request, including stored pictures and cached fragments, while either gate is on. It cannot recall pictures that browsers or a CDN cached before a gate was turned on (purge the CDN if that matters), copies that others saved, emails already sent, search engine caches, or copies on connected platforms before their next update.

## Turning a gate off

Turning `profile_visibility` off removes the control. Settings members already chose stay. Turning `public_profiles` off shows names again everywhere, including for people who opted out of credits, so announce it before you do. Stored pictures go back to the earlier rule: a signed-out reader gets only the pictures of public profiles.
