# Backpack coordinator operations

Implemented locally on 16 November 2026. Hosted migrations were applied on
25 November 2026; coordinator grants, production baselines, awards and emails
remain unperformed. Qualification and sending remain disabled. See the
[hosted rollout record](../docs/hosted-backpack-rollout-2026-11-25.md).

This phase replaces direct private-table editing for household review, special
cases, backpack records and baseline approval. The interface is at
`/admin/backpacks`, linked from the admin navigation. See [backend setup](README.md)
for prerequisites, adopted committee requirements and outstanding rollout work.

## Authorization and activation

For an isolated CLI-managed Docker test instance, see
[local Supabase testing](../docs/local-supabase.md). It applies these migrations
locally, creates synthetic accounts and configures the local coordinator page.

The coordinator RPC `backpack_admin(text,jsonb)` requires both active
`administrator` and `backpack_coordinator` roles for a confirmed, participating
account. The dedicated private table is `app_private.user_roles`; the additive
`20261125010000_project_roles.sql` migration replaces `backpack.coordinators`.
Editable Auth metadata and browser-supplied roles/reviewer IDs are never trusted.
Coordinator permissions do not waive questionnaire, historical-path or household
requirements. See [application roles](../docs/project-roles.md) for the full model.

A database owner must bootstrap approved roles in the target environment. To appoint
an approved administrator who will also coordinate backpacks:

```sql
insert into app_private.user_roles(user_id, role, note)
select u.id, r.role, 'Approved administrator and backpack coordinator'
from auth.users u
cross join (values ('administrator'), ('backpack_coordinator')) as r(role)
where u.email = '<confirmed coordinator email>' and u.email_confirmed_at is not null
on conflict (user_id, role) do update set active=true, note=excluded.note;
```

Grant just `administrator` for an administrator who should not coordinate backpacks.
Revoke an individual role by setting its row's `active=false`; revoking administrator
also removes effective coordinator permission. Only a database owner can change
roles. The application and worker cannot grant roles or enable qualification/email
through role management. Existing coordinator rows are copied, including inactive
appointments and their provenance, but never automatically promoted to administrators.
Existing metadata-based administrator appointments must be reviewed and granted
explicitly; they are not imported.

After the reviewed migrations are applied to staging, enable the HTTP bridge with
`BACKPACK_ADMIN_ENABLED=true`. It defaults to false in `.env.example`. This switch
is independent of the assessment and email-worker switches. No new secret or
service-role key is needed for the coordinator endpoint; it uses the signed-in
user's Supabase JWT.

## Coordinator interface

### Navigation and access

The server resolves the signed-in caller's effective roles through the own-account
`project_roles()` RPC and supplies them to the session. **Administrator** appears
only for administrators; **Backpack programme**, labelled **Coordinators only**,
appears only for accounts with both roles. Desktop and mobile share the same
links. The administration landing page and sidebar apply the same visibility rule.
Participants find their own backpack status within **Profile** at
`/profile#backpack-status`. The six coordinator work areas are tabs within
`/admin/backpacks`, not separate routes.

Server guards also protect direct requests: `/admin` and its reports require the
administrator role; `/admin/backpacks` and `/api/backpack/admin` require both roles.
Unauthenticated page requests redirect to sign-in; missing roles return 403 and
failed role checks return 503 for privileged routes. Ordinary participant pages
remain available if the role lookup fails, with privileged links hidden. The
coordinator SQL RPC independently checks the same live roles. The tools still
require `BACKPACK_ADMIN_ENABLED=true`; role appointments do not enable sending.
Role revocation takes effect on the next server request, even for an existing
session. An already displayed navbar updates on navigation or reload.

`/api/backpack/admin` and `/api/backpack/status` are application endpoints, not
pages to navigate to. `/api/backpack/dispatch` is reserved for the authenticated
worker. `/auth/removed` is reached automatically when a removed participant tries
to sign in or use a protected page.

Apply `20261116010000_backpack_coordinator_ui.sql` after the coordinator migration.
The page and its API share `BACKPACK_ADMIN_ENABLED`; both database roles remain
mandatory even for users who can access other admin pages. Participant data is
loaded using the signed-in JWT and responses are private and uncached. Disabled,
unauthenticated or unauthorized users receive no participant snapshot. Revoked
access clears displayed participant data on the next request.

The page provides four work areas:

- **Households:** search names, email, address or property ID; filter and paginate
  participants; select the complete proposed membership and nominate a contact.
  Opening a household loads every existing member regardless of search/pagination.
  Preview the evidence, record a reason and confirm. Stale evidence requires a new
  preview. Existing award/notification history can prevent a move.
- **Special cases:** review pre-cutoff/no-kit accounts and record a decision with
  a reason. Approval does not waive questionnaire requirements.
- **Backpacks:** record historical awards or qualified new allocations, search
  existing records, record known delivery and preview/import historical CSV data.
- **Baseline:** inspect configured rules and blockers, run a silent baseline,
  select its recorded summary and approve readiness with a review note. Changed
  evidence requires another run. Approval does not turn on sending.

The default operation mode is historical reconciliation. The explicit live option
is available only for an already activated programme with approved readiness.
The page displays policy/worker state but cannot enable the programme or email.

### Historical CSV format

Choose a file or paste CSV, preview the matches, enter a provenance note and then
explicitly import. Required headers are `reference,email`; optional headers are
`awarded_at,delivered_at,note`. References must be stable source-register IDs.
For example:

```csv
reference,email,awarded_at,delivered_at,note
register-001,person@example.org,,,Historical register; dates unknown
register-002,other@example.org,2026-10-01T10:00:00+10:00,,Allocation recorded
```

The preview resolves exact email matches to confirmed households and blocks
ambiguous/unresolved matches, repeated references and multiple rows for one
household. Batches are limited to 50 rows and 128 KiB. Files are parsed locally;
only individual reviewed award requests are submitted. Imports are sequential,
not a single transaction: completed rows stay recorded if a later row fails.
The page retains row results and stops at the first failure. Reusing the same
references/facts allows safe retry; conflicting history requires reconciliation.

Blank historical dates stay unknown. CSV timestamps require an explicit timezone
(`Z` or offset). Manual date inputs offer Australia/Sydney or UTC and reject
nonexistent/ambiguous daylight-saving times. Readable dates display Sydney time.

## Request format

Send same-origin JSON POST requests to `/api/backpack/admin`, while signed in:

```js
async function backpack(action, args = {}) {
 const response = await fetch('/api/backpack/admin', {
  method: 'POST',
  credentials: 'same-origin',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ action, arguments: args })
 });
 const body = await response.json();
 if (!response.ok) throw new Error(body.error);
 return body.result;
}

const snapshot = await backpack('snapshot', { limit: 50, offset: 0 });
const readiness = await backpack('baseline_preview');
```

Browsers supply the Origin header automatically. The endpoint requires the exact
same origin, bounds request bodies to 16 KiB, rejects unknown actions/arguments
and sets `Cache-Control: private, no-store`. It never forwards an
actor/reviewer ID.
Database authorization is also enforced on direct RPC calls. Raw SQL/provider
error text is not returned to clients.

## Operations

- `snapshot`
  - Arguments: Optional `limit` (1–100), `offset` (0–100000), `search` (up to
    120 characters), `filter`.
  - Behaviour: Paginated coordinator member report, matching addresses/property
    evidence, safe policy settings, readiness, notification counts and recent
    baseline runs. Filters: all, pending, special_case, incomplete, qualified,
    awarded.
- `household_details`
  - Arguments: `household_id`.
  - Behaviour: Complete household membership and review evidence, independent of
    directory pagination.
- `list_awards`
  - Arguments: Optional `limit`, `offset`, `search`.
  - Behaviour: Paginated award records with contact/member information and
    delivery history.
- `baseline_preview`
  - Arguments: None.
  - Behaviour: Read-only readiness counts. Does not assess users or create
    candidates. `assessable_accounts` means confirmed non-test accounts, not
    households entitled to an award.
- `preview_household`
  - Arguments: `household_id`, `member_ids`.
  - Behaviour: Read-only preview of proposed members and related
    household/history evidence, with a revision token. A property ID never
    automatically merges accounts.
- `confirm_household`
  - Arguments: `household_id`, `member_ids`, `contact_user_id`, `revision`,
    optional `property_id`, `note`, optional `mode`.
  - Behaviour: Confirm a reviewed household and nominate its contact. Requires a
    current preview and every existing target member. Default mode reassesses
    without emails and invalidates baseline approval.
- `decide_special_case`
  - Arguments: `user_id`, `programme`, `decision`, `note`, optional `mode`.
  - Behaviour: Record pending/approved/declined with the authenticated reviewer
    and timestamp. Does not waive required answers. Default mode reassesses
    without emails and invalidates baseline approval.
- `record_award`
  - Arguments: `household_id`, `programme`, `reference`, `historical`, `note`;
    optional `original_user_id`, `awarded_at`, `delivered_at`, `mode`.
  - Behaviour: Record/import one award for the resolved household. Reference
    provides replay protection. Historical unknown dates stay NULL. A current
    award requires enabled policy and current qualification.
- `record_delivery`
  - Arguments: `award_id`, `delivered_at`, `note`, optional `mode`.
  - Behaviour: Record a known delivery once. Repeating the same fact is harmless;
    a conflicting date requires reconciliation rather than overwriting history.
- `run_baseline`
  - Arguments: `policy_id`, `note`.
  - Behaviour: Run the no-email baseline for the current policy and retain its
    evidence fingerprint, summary and reviewer. Unconfigured preparation runs
    are allowed but cannot be approved as ready.
- `review_baseline`
  - Arguments: `run_id`, `note`.
  - Behaviour: Approve a still-current, blocker-free baseline. Records
    reviewer/time and sets the policy's baseline-completed timestamp. Never
    enables email.

Use UUIDs for identifiers and ISO 8601 timestamps with explicit `Z` or UTC
offset.
Notes must contain 1–2000 characters. A reference must contain 1–200 characters.
The historical flag is an explicit boolean, not a string. One household review
accepts at most 50 distinct member IDs. Unknown/malformed values are rejected by
the API and revalidated in the database where the relevant invariants are enforced.

### Historical and live operation modes

The four household/case/award/delivery actions accept `mode`:

- Omit it, or use `baseline`, for historical reconciliation. Email dispatch must
  be paused (`email_enabled=false`) with no processing jobs. These actions assess
  quietly, invalidate old baseline approval and never queue new email jobs.
- Use `live` explicitly for ongoing reviews after launch. This requires an already
  enabled, email-enabled programme with reviewed baseline readiness; it cannot
  activate any of those settings. It refuses changes to a household with an
  in-flight notification. Confirming a genuinely new household or approving its
  special case can then queue exactly one qualification event through the existing
  assessment logic. Live changes preserve the programme's initial readiness,
  like normal post-launch profile saves.

Historical award imports are never permitted in live mode. New allocations and
known deliveries can use live mode, with current qualification required for a new
award. Existing award/notification history guards still apply in both modes.
Claims and coordinator operations share a transaction lock; no database lock is
held during the external email HTTP request. A claimed send must finish or be
reconciled before a conflicting household change.

The default remains the quiet historical path. Do not label historical work live
to avoid baseline review, or label a new post-launch household baseline if you
intend its first qualification to notify the contact. Neither mode fabricates a
sent/accepted timestamp. Only the delivery worker records provider acceptance.

## Household review workflow

1. Run a preparation baseline if member candidates do not exist yet. Each user gets
   a separate pending candidate even when several users share a property ID.
2. Use the snapshot to identify related accounts. Inspect the real property and
   household evidence; multiple households at one address remain legitimate.
3. Choose the existing candidate household that will represent the group. Preview
   the full intended membership with `preview_household`.
4. Review its members, current addresses, property identifiers and related history.
   No property ID is mandatory where manual evidence establishes a household;
   record the reason in the review note. Supply the reviewed property ID or NULL.
5. Submit `confirm_household` with the returned revision, all target members and
   one nominated confirmed member as contact. Use the default baseline mode for
   historical rollout; use explicit live mode for genuinely new post-launch reviews.
   The server records the actual actor.
6. A 409 stale-preview response means evidence changed: preview and review again.
   Do not automatically retry an old revision or remove a conflicting member.

Moves involving an award, notification or prior qualification remain blocked by
the first-phase history guards. A conflicting group needs explicit reconciliation
of its history; this API does not erase records or silently transfer entitlement.
Vacated candidate rows remain as historical records. Address edits invalidate the
affected membership as before. A contact change can be made through a fresh full
household preview/confirmation; it does not reset award or notification history.
A changed payload after an attempted send still requires delivery reconciliation.

## Historical awards and current allocations

Import one record per request using a stable source reference, for example a
register row ID. The same programme/reference and facts return the existing award;
a different household or conflicting supplied facts produces a conflict. Another
reference for an already-awarded household also produces a conflict. A reference
is an identifier, not a deduplication mechanism based on names or email addresses.

An original user, when supplied, must belong to the confirmed household. Keep
the source reference and meaningful provenance note. Set missing historical
award and delivery dates to NULL or omit them; the server does not guess dates.
Recording a later known delivery does not fill in an unknown award date. A replay
of the import after delivery preserves that delivery record.

For `historical=false`, the household must independently satisfy current policy.
An omitted award time records the actual allocation time. Replays reuse that time.
Future dates and delivery before a known award date are rejected. Historical
awards do not need to pass today's questionnaire requirements, but do need resolved
household attribution. Neither import nor allocation modifies historical `kit_date`.

Awards suppress safe pending notifications for that household. Pending jobs with
uncertain delivery move to manual review instead of being labelled sent. Accepted
emails retain their original acknowledgement/history.

## Baseline approval workflow

1. Finalise the programme's cutoff, catalogue/scope, exclusions and approval using
   the first-phase policy setup. Keep sending disabled.
2. Resolve household memberships, nominate contacts, reconcile historical awards
   and decide pre-cutoff/no-kit special cases. These edits invalidate any earlier
   baseline-completed timestamp.
3. Run `baseline_preview` to inspect readiness; it reports configuration, missing
   assessments, unresolved memberships, missing contacts and pending special cases.
4. Run `run_baseline` for the current policy. This records the real inputs used
   for the baseline without producing email jobs or artificial dates.
5. Inspect the summary and report, then submit `review_baseline` with its run ID.
   Approval rejects an unconfigured policy, outstanding blockers, an old policy
   or evidence that changed after the run. Rerun and review after such changes.
6. An approved review records readiness only. The separate email policy/environment
   switches and authenticated schedule still require deliberate later activation.

Baseline fingerprints cover relevant account/profile data, memberships,
household records, review evidence, special cases, awards and rule configuration.
They do not read password hashes, tokens, SMTP passwords or API keys. Baseline runs
and reviews take brief database maintenance locks to keep that snapshot consistent,
not locks held while an operator reads the report in their browser.

Read-only actions do not create audit entries. Successful mutations record
actor, action, mode where applicable, note, target and relevant evidence in
private `coordinator_audit`. Duplicate award imports, identical delivery updates
and repeated approval of the same baseline do not create duplicate mutation entries.
Existing assessment/email history remains
separate and no operation fabricates an accepted/sent email timestamp.

## Verification and remaining work

The `npm run test:backpack` suite includes API authorization, request bounds,
strict action validation, CSRF checks, safe errors, JWT forwarding, page access
guards, CSV parsing, Sydney/UTC conversion and component compilation/accessibility
warnings. The database test script runs coordinator SQL in a second fresh synthetic
database, independently of the first-phase qualification/concurrency suite. It
covers actual authenticated RPC execution, revocation, stale previews/baselines,
blockers, merges, idempotence,
unknown dates, special cases, duplicate/current-award protection and authorized,
bounded UI read models without sensitive questionnaire answers.

Run `npm run test:backpack:ui -- --playwright-module /absolute/path/to/playwright/index.mjs`
with an available Playwright install and Chromium browser. The harness uses a
temporary local Vite server and synthetic participants only, validates requests
against the API action validator, and blocks external requests. It exercises stale
household/baseline handling, partial membership, cases, historical/CSV imports,
delivery, revoked access and mobile layout. It does not validate real Auth cookies,
production data or email delivery.

The rollout inputs, real Auth sign-in/refresh validation and staging deployment
remain outstanding, along with provider delivery webhooks and final
policy configuration. A disabled scheduler is supplied; activation remains a rollout step. No automatic email activation is included.

## Committee returns and revised policy (23 November 2026)

The first two additive `20261123*` migrations add nullable questionnaire columns,
committee-v2 configuration, reviewed historical evidence/exclusions, own-account
status and bounded notification history. Historical catalogue seeds are immutable;
`config/catalogues/2026-11-proposed-v1.json` preserves the original definition.
The current seed and policy are generated/checked by
`node scripts/generate-backpack-catalogue.mjs [--check]`.

The adopted committee requirements are Q2, Q4, Q5, Q6, Q9, Q10, Q13, Q14, Q17, Q36 and
conditional Q36a. It excludes the other 25 active IDs. Q27–Q33 are retired without
erasing answers. Q13 is a new nullable boolean; its old asset description remains
available as historical text. No/zero/None remain valid answers where applicable.

The committee’s supplied requirements are adopted: the cutoff is **1 October 2025
at 00:00 Australia/Sydney** (`2025-09-30T14:00:00Z`), including registrations at that
instant as new entrants. Q36a requires at least one gate type only when Q36 is Yes;
Q5a is optional, including when truck access is Other. These need no further
committee confirmation.

`20261123020000_adopt_committee_requirements.sql` records these three requirements
and removes their obsolete confirmation entries for matching committee-v2 policies.
It retains any other pending entries and preserves approval/activation flags.
Earlier migrations remain unchanged; the initial policy snapshot is retained in
`config/policies/2026-11-committee-v2.initial.json`. The catalogue is also frozen in
`config/catalogues/2026-11-committee-v2.json`; its draft status is historical metadata,
not the current policy-adoption state. Both seed and adoption migration are checked
by the catalogue generator.

**Operational approval, qualification activation and sending remain disabled.**
On 25 November 2026 the user confirmed the spreadsheet interpretation and corrected
its malformed date. On 5 December 2026 the committee confirmed that the six unmarked
rows received neither an Emergency Starter Kit nor a backpack
(`20261205010000_resolve_unmarked_rows.sql`). On 6 December 2026 the committee
approved the email wording and agreed to Helen's and Christine's phone numbers in the
incomplete-survey email (`20261206000000_approve_email_settings.sql`). No
confirmation entries remain. Approval, baseline review, qualification and sending
are still separate operational steps.

### Email settings (set at activation, not in migrations)

The approved wording is in `20261205020000_committee_email_wording.sql`. The contact
values are columns on `backpack.policies`, set by a database administrator before
the first assessment (an assessed policy is immutable except for its switches), so
they never enter this public repository:

| Column              | Value                                                                   |
| ------------------- | ----------------------------------------------------------------------- |
| `sender`            | `The SOC team <team@strengthenourcommunity.au>`                         |
| `reply_to`          | The committee's SOC Gmail address                                       |
| `coordinator_email` | The committee's SOC Gmail address (receives the BCC copies)             |
| `profile_url`       | HTTPS sign-in/profile URL of the deployed site                          |
| `contact_line`      | Optional one-line phone contact appended to the incomplete-survey email |

Resend cannot send from a Gmail address; only a verified domain can be the sender.
Confirmed 5 December 2026: Supabase Auth's custom SMTP uses `smtp.resend.com` with
sender `team@strengthenourcommunity.au`, so the domain is already verified in that
Resend account and survey emails use the same sender. A send-only `RESEND_API_KEY`
from that account is set in Vercel (sensitive, Production only). Before enabling
email in production, confirm a controlled test send on the staging environment.

The source’s Has Kit marker means an Emergency Starter Kit before the cutoff and
a backpack on or after it. Source row 39’s `26/1123` is confirmed as **26/11/2023**.
Removal requests mean **removed from the project**, with the account, answers and
history preserved. These decisions are recorded in
`config/committee-reconciliation-rules.json` and the additive
`20261125000000_committee_clarifications_and_removal.sql` migration. Earlier migration
seeds are unchanged. That migration removed the two resolved confirmation entries
and added the unmarked rows as a gate, which the 5 December migration then resolved.

These continue to gate qualification/readiness until resolved. Clarifying the
spreadsheet does not apply its records, approve a baseline or enable sending.

The private spreadsheet contains 70 rows: **30 starter-kit candidates, 19 backpack
candidates, 15 removal requests and six unmarked rows (no previous award)**. The correction
is applied to the derived report, leaving the original CSV and checksum unchanged.
The report’s confirmed interpretation is bound to that checksum and source row;
it is not applied to an unrelated spreadsheet. Source values and correction notes
are retained for audit. All records still require account/household matching and
an explicit reviewed action. Unmarked rows are labelled “no previous award”: there
is nothing to record for them, and their eligibility is assessed on the core
questions like anyone else's. Prepare the ignored local report with:

```bash
npm run committee:prepare -- 'data/committee/<source.csv>'
```

Optional `--match-local` adds a read-only inventory match against the fixed local
Supabase instance on port 54821. It refuses hosted URLs. Normal local sample
accounts will not match real committee participants. The report includes private
source details and must remain ignored. Its summary contains no personal details.
The command makes no database changes; every decision starts pending.

In **Committee returns**, load that report, choose a row and explicitly choose
starter kit, backpack, or removal from the project. Resolve the current account, compare
its registration/history and confirm the identity (including possible reused email
addresses). Confirmed spreadsheet interpretations/corrections are shown and copied into the
record’s provenance. Any further date correction needs a separate explanation; the original source
value remains unchanged. Unknown dates stay unknown. No batch import runs.
Backpack records require a reviewed household; email and address alone do not merge
households. Existing `kit_date` and `kitdate` values are shown and preserved.
Reviewed kit evidence is separate from Auth metadata. Historical backpack dates
use `source_awarded_on`; no award/delivery timestamp is invented from a calendar date.

A SHA-256 source hash and row number identify each reviewed decision. Repeating
that decision is idempotent; reusing the same reference for another person, award
type or date is rejected. A removal preserves Auth/profile/history and can be
reviewed/restored with `set_account_exclusion` (`excluded:false`, a new reference and
a review note). It suppresses safe pending jobs;
uncertain delivery still requires manual reconciliation. No deletion is implemented.

After historical reconciliation, review remaining rollout inputs and sender settings, record
approval, and clear the private policy's pending confirmations through the existing
restricted policy-administration process. Any changed input invalidates the baseline
fingerprint. Run and review a fresh silent baseline before enabling email. Existing
users receive assessments without an email-assessed/sent timestamp. Confirm policy
and baseline readiness on staging before production; migrations alone do not approve
rules or send messages.

## Participant status and email operations

`BACKPACK_PARTICIPANT_STATUS_ENABLED` defaults to false. Local setup enables it
after migrations. `/api/backpack/status` uses the authenticated user's JWT and
returns only their own missing IDs/labels and coarse household state. The profile
panel links to the relevant sections; a qualifying participant can dismiss its
congratulations message. Dismissal is per account/policy and never marks email sent.
Unapproved policy inputs do not show a qualifying verdict.

**Emails** provides bounded, status-filtered history, intended/frozen recipients,
BCC, provider acknowledgements and processing errors. Provider acceptance means
accepted for processing, not delivered; there is no manual “mark sent” action and
no delivery webhook yet. Reconcile uncertain results before retrying.

`.github/workflows/backpack-dispatch.yml` supplies a 15-minute schedule with at most
five dispatch requests per run. Both scheduled and manual runs skip unless repository
variable `BACKPACK_SCHEDULE_ENABLED=true`. Before an explicitly approved activation,
configure `BACKPACK_DISPATCH_URL` (HTTPS `/api/backpack/dispatch`) and secret
`BACKPACK_WORKER_SECRET`, plus the application/DB worker and policy email gates.
The runner stops on disabled/quota/error responses, never logs the secret, and
preserves server-side claims/idempotency. GitHub schedules may run late; monitor
workflow failures and the Emails view. The existing Vercel keepalive is unchanged.
No repository variables, secrets, hosted migrations or schedule activation are
performed by this implementation.

## Removed-project sign-in behaviour

`config/project-access.json` maintains the administrator address, currently
**Yes
m>**. This is a public contact address, separate from the
email sender/reply-to/BCC settings, and is not a sending credential.

A verified sign-in for a removed account redirects to `/auth/removed` without
establishing an application session. The notice states that participation was
removed, that saved information was retained, and links to the administrator.
Invalid credentials retain the ordinary sign-in failure; no public email lookup
reveals whether an account is removed. The notice uses a normal page/title and
keyboard-accessible contact/return links.

Existing sessions are checked server-side before profile, survey, coordinator and
application API access. Removed participants get the notice or a 403 JSON response;
logout stays available. Checks are independent of the backpack status/email flags.
A missing/failing access check returns a generic 503 before protected handlers run.
The own-only `project_is_removed()` RPC reads the explicit removal flag, not test
or confirmation status, and accepts no account parameter. A restrictive profile
RLS policy also denies direct data-API reads/writes from an old removed token while
preserving existing ownership policies for active participants. Auth accounts,
profiles and histories are not deleted or permanently banned. Reviewed restoration
clears the removal flag and permits access again.

**Apply the new migration before deploying this access-checking app version.**
Without that RPC, protected requests fail closed until migrations are present.
The unresolved six rows remain pending source evidence, not automatic removals or
award decisions. Sending and baseline approval require their later resolution.
