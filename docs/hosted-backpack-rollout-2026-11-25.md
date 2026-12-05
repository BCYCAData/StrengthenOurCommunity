# Hosted backpack database rollout — 25 November 2026

Applied to Supabase project `oiwbamoupmoudqwautha` using the linked CLI. This was a
database-only rollout: the Vercel application was not redeployed and no runtime
environment variables or scheduler settings were changed.

## Applied migrations

All 11 repository migrations from `20261115000000_backpack_programme.sql` through
`20261125010000_project_roles.sql` completed successfully. The six older production
migration records were retained. The final hosted history contains 17 versions.

The CLI initially refused to push because the six older production versions were
absent from this repository. Their stored migration files were fetched into an
isolated, ignored work directory; none were marked reverted or replayed. The 11
pending migrations were copied there with transaction-local `lock_timeout='3s'`
and `statement_timeout='120s'`. Repository migration files were not modified.
Vault updates, role SQL files and seed data were not included in the push.

## Verification

Before/after fingerprints matched for:

- Account count and existing account metadata.
- Profile count and all existing profile values, excluding the three new nullable columns.
- Existing public function definitions, including legacy reports and Auth helpers.
- Existing Auth/profile triggers and existing profile RLS policies.
- The existing profile RLS-enabled state.

A read-only transaction using the authenticated database role verified that an
existing account could still read its own profile, was not excluded from the
project, and had no administrator or backpack coordinator permission. The
transaction was rolled back without modifying participant data.

The deployed site's `/`, `/auth/signin`, `/about` and `/contact` pages returned
HTTP 200 before and after, with identical response-body hashes. These checks do
not constitute a new production signup or a full browser test of every workflow.

## State after rollout

Both policy versions have `enabled=false`, `email_enabled=false`, no operational
approval and no completed baseline. There are no role assignments, account
exclusions, committee decisions, assessments, baseline runs, awards, email jobs
or processing errors. `app_private.user_roles` has RLS enabled and replaces the
old coordinator allowlist. `project_roles()` and `project_is_removed()` exist.

No committee records were imported, no accounts were removed, and no email was
sent by the rollout. The sign-in evidence trigger can record subsequent genuine
sign-ins independently of qualification activation.

## Local operational artifacts

The ignored directory `.supabase-local/hosted-rollout-20261125/` contains the
pre-migration Auth/public schema snapshot, fetched migration history, source
checksums, application log, before/after verification snapshots and public-page
checks. It is restricted to the local user. The schema snapshot is not a full
data backup; the platform backup listing returned no available backup entries.

Keep the historical versions intact. If using the isolated work directory for a
future push, first copy/review the new migration and run a fresh dry run. A normal
push from the repository still needs the older production history reconciled
locally; do not mark valid production history reverted to bypass that check.

Administrator appointments, historical reconciliation, baseline review, deployment
of the new application, qualification activation and email activation remain
separate rollout steps. See [application roles](project-roles.md) and
[coordinator operations](../supabase/coordinator-operations.md).
