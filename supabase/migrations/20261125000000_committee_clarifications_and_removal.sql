-- User decisions recorded 25 November 2026; no account deletion or sending activation.
begin;
alter table backpack.policy_review_requests
 add column resolved_rollout_decisions jsonb not null default '[]'::jsonb
 check (jsonb_typeof(resolved_rollout_decisions)='array');
-- BEGIN GENERATED COMMITTEE CLARIFICATIONS
update backpack.policy_review_requests r
set pending_confirmations=(
 select coalesce(jsonb_agg(value order by ord),'[]'::jsonb)
 from jsonb_array_elements(r.pending_confirmations) with ordinality as items(value,ord)
 where not '["Award type for post-cutoff Has Kit spreadsheet rows.","Malformed spreadsheet date 26/1123."]'::jsonb @> jsonb_build_array(value)
) || (
 select coalesce(jsonb_agg(value),'[]'::jsonb)
 from jsonb_array_elements('["Significance of the six unmarked spreadsheet rows."]'::jsonb) items(value)
 where not r.pending_confirmations @> jsonb_build_array(value)
), resolved_rollout_decisions='[{"confirmation":"Award type for post-cutoff Has Kit spreadsheet rows.","resolution":"Has Kit entries on or after 1 October 2025 mean historical backpacks; earlier entries mean Emergency Starter Kits.","recorded_on":"2026-11-25"},{"confirmation":"Malformed spreadsheet date 26/1123.","resolution":"Source date 26/1123 is confirmed as 26/11/2023.","recorded_on":"2026-11-25"}]'::jsonb
from backpack.policies p where p.id=r.policy_id and p.catalogue_version='2026-11-committee-v2';
-- END GENERATED COMMITTEE CLARIFICATIONS

-- Explicit project-removal flag, separate from confirmation/test-account filtering.
-- The caller cannot choose another account or enumerate removals by email.
create function public.project_is_removed() returns boolean
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'Sign in required' using errcode='42501'; end if;
 return exists(select 1 from backpack.account_exclusions where user_id=auth.uid() and excluded);
end $$;
revoke all on function public.project_is_removed() from public,anon,authenticated,service_role;
grant execute on function public.project_is_removed() to authenticated;

-- Old authenticated tokens must not bypass the web notice through the data API.
-- A restrictive policy supplements existing ownership policies; it grants no access.
alter table public.profile enable row level security;
create policy project_participation_required on public.profile as restrictive
 for all to authenticated
 using (not public.project_is_removed()) with check (not public.project_is_removed());
commit;
