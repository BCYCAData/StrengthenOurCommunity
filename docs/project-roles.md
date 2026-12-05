# Application roles

`app_private.user_roles` is the dedicated authorization table. It is private, has
RLS enabled, and can only be changed by a database owner. Each `(user_id, role)`
row records `active`, `added_at` and a required appointment/revocation note.

| Effective role | Required active rows | Navigation and access |
| --- | --- | --- |
| Participant | None | Profile and own backpack status |
| Administrator | `administrator` | Administrator link, `/admin` and reports |
| Backpack coordinator | `administrator` and `backpack_coordinator` | Backpack link, coordinator page/API and coordinator SQL operations |

Accounts must be email-confirmed and not removed from the project. Neither
`user_metadata.bcycadata` nor other Auth metadata grants these permissions. A lone
coordinator row without an active administrator row gives no coordinator access.
The coordinator feature switch remains independent of role grants.

## Appointments

After applying all repository migrations, use database-owner SQL with a verified
account ID or an approved confirmed email. For an administrator appointment:

```sql
insert into app_private.user_roles(user_id, role, note)
select id, 'administrator', 'Reviewed administrator appointment'
from auth.users
where email = '<approved confirmed email>' and email_confirmed_at is not null
on conflict (user_id, role) do update set active=true, note=excluded.note;
```

To give that administrator backpack permission, repeat with `backpack_coordinator`.
Record the actual reason for each appointment. There is no browser or worker API
for granting roles, and no application service key is needed to read one's roles.

To revoke backpack permission while retaining administrator access:

```sql
update app_private.user_roles
set active=false, note='Reviewed revocation of backpack coordinator permission'
where user_id = '<reviewed account UUID>' and role='backpack_coordinator';
```

Revoking `administrator` removes both effective permissions while preserving the
coordinator row. Re-enabling administrator will restore coordinator access if its
row is still active, so revoke both rows when removing all privileged access.
Appointments and revocations never alter award history or email activation.

## Server checks and deployment

`project_roles()` accepts no user ID. It resolves the JWT caller and returns only
their two effective permission flags, not the role roster. Server hooks load these
flags into the session for navigation. Privileged routes fail closed on missing
roles or unavailable role lookup; ordinary participant pages remain usable with
privileged links hidden. The coordinator database RPC independently checks roles
on every operation. Existing sessions do not bypass revocation. An already loaded
navbar reflects changed roles after navigation or reload.

`GET /api/project/roles` returns only the signed-in caller's effective flags with
`Cache-Control: private, no-store`. The navbar refreshes through this endpoint on
sign-in and navigation, including on prerendered public pages. It clears stale
flags and ignores late responses after sign-out, account switches or a newer
request. During prerendering, the server guard defers to SvelteKit so build-time
requests cannot become permanent hosting redirects for administrator pages.

Apply `20261125010000_project_roles.sql` before the application update. It copies
existing coordinator appointments and their active state, original date and note,
then removes `backpack.coordinators`. It intentionally grants no administrator
roles: review and explicitly appoint administrators before switching the app.
Earlier migrations remain unchanged so existing databases can upgrade in order.
Missing role RPCs hide privileged navigation and return 503 on privileged routes.

Local synthetic setup assigns both roles to `coordinator@example.test`. No hosted
roles are granted by local startup or tests. Verification includes isolated upgrade
tests, role spoofing/revocation checks and Auth/application end-to-end tests.
