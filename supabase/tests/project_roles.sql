-- Run after upgrading a database with two existing coordinator appointments.
\o /dev/null
create function pg_temp.assert(ok boolean,message text) returns void language plpgsql as $$
begin if ok is distinct from true then raise exception 'FAIL: %',message; end if; end $$;
create function pg_temp.denied(query text) returns void language plpgsql as $$
begin
 begin execute query;
 exception when insufficient_privilege then return; end;
 raise exception 'FAIL: query unexpectedly allowed: %',query;
end $$;
select pg_temp.assert(to_regclass('backpack.coordinators') is null,'old allowlist removed');
select pg_temp.assert((select count(*)=2 from app_private.user_roles),'appointments copied without administrator grants');
select pg_temp.assert((select active and note='Existing active appointment' and added_at='2026-01-01'::timestamptz from app_private.user_roles where user_id='00000000-0000-0000-0000-000000000090'),'active appointment provenance preserved');
select pg_temp.assert((select not active from app_private.user_roles where user_id='00000000-0000-0000-0000-000000000091'),'revoked appointment preserved');
select pg_temp.assert(not has_function_privilege('anon','public.project_roles()','execute'),'anonymous cannot inspect roles');
select pg_temp.assert(not has_schema_privilege('authenticated','app_private','usage'),'role table schema is private');
select pg_temp.assert(not has_table_privilege('authenticated','app_private.user_roles','insert'),'participant cannot self-promote');
select pg_temp.assert(not has_table_privilege('service_role','app_private.user_roles','update'),'worker cannot grant roles');

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000090',false);
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":false,"backpack_coordinator":false}'::jsonb,'coordinator appointment and editable admin metadata do not grant admin access');
select pg_temp.denied($q$select public.backpack_admin('snapshot')$q$);
select pg_temp.denied($q$select * from app_private.user_roles$q$);
select pg_temp.denied($q$insert into app_private.user_roles(user_id,role,note) values(auth.uid(),'administrator','Self promotion')$q$);
reset role;

insert into app_private.user_roles(user_id,role,note) values
 ('00000000-0000-0000-0000-000000000090','administrator','Reviewed administrator appointment'),
 ('00000000-0000-0000-0000-000000000091','administrator','Administrator only');
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":true,"backpack_coordinator":true}'::jsonb,'both active roles enable coordinator');
select public.backpack_admin('snapshot');
reset role;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000091',false);
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":true,"backpack_coordinator":false}'::jsonb,'administrator alone is not a coordinator');
select pg_temp.denied($q$select public.backpack_admin('snapshot')$q$);
reset role;

select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000090',false);
update app_private.user_roles set active=false where role='administrator';
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":false,"backpack_coordinator":false}'::jsonb,'revoking admin removes both effective permissions on an existing token');
select pg_temp.denied($q$select public.backpack_admin('snapshot')$q$);
reset role;
update app_private.user_roles set active=true where role='administrator';
update auth.users set email_confirmed_at=null where id='00000000-0000-0000-0000-000000000090';
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":false,"backpack_coordinator":false}'::jsonb,'unconfirmed accounts have no effective roles');
select pg_temp.denied($q$select public.backpack_admin('snapshot')$q$);
reset role;
update auth.users set email_confirmed_at=now() where id='00000000-0000-0000-0000-000000000090';
insert into backpack.account_exclusions(user_id,excluded,external_reference,note,recorded_by)
 values('00000000-0000-0000-0000-000000000090',true,'role-test-removal','Synthetic removal','00000000-0000-0000-0000-000000000091');
set role authenticated;
select pg_temp.assert(public.project_roles()='{"administrator":false,"backpack_coordinator":false}'::jsonb,'removed participants have no effective roles');
select pg_temp.denied($q$select public.backpack_admin('snapshot')$q$);
reset role;
select set_config('request.jwt.claim.sub','',false);
select pg_temp.denied($q$select public.project_roles()$q$);
\o
select 'Dedicated role migration, grants, metadata spoofing, subset and revocation tests passed' as result;
