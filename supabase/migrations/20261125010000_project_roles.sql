-- Central application roles. No metadata-based grants or automatic admin promotion.
begin;
create schema app_private;
revoke all on schema app_private from public,anon,authenticated,service_role;

create table app_private.user_roles (
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null check(role in ('administrator','backpack_coordinator')),
 active boolean not null default true,
 added_at timestamptz not null default now(),
 note text not null check(nullif(btrim(note),'') is not null),
 primary key(user_id,role)
);
alter table app_private.user_roles enable row level security;
revoke all on app_private.user_roles from public,anon,authenticated,service_role;

-- Preserve the old appointments, including inactive ones and their provenance.
-- Coordinator appointments alone do not grant the broader administrator role.
insert into app_private.user_roles(user_id,role,active,added_at,note)
 select user_id,'backpack_coordinator',active,added_at,note from backpack.coordinators;

create function public.project_roles() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=auth.uid(); administrator boolean:=false; coordinator boolean:=false;
begin
 if actor is null then raise exception 'Sign in required' using errcode='42501'; end if;
 if exists(select 1 from auth.users u where u.id=actor and u.email_confirmed_at is not null)
    and not exists(select 1 from backpack.account_exclusions e where e.user_id=actor and e.excluded) then
   select exists(select 1 from app_private.user_roles r where r.user_id=actor and r.role='administrator' and r.active),
          exists(select 1 from app_private.user_roles r where r.user_id=actor and r.role='backpack_coordinator' and r.active)
     into administrator,coordinator;
 end if;
 return jsonb_build_object('administrator',administrator,'backpack_coordinator',administrator and coordinator);
end $$;
revoke all on function public.project_roles() from public,anon,authenticated,service_role;
grant execute on function public.project_roles() to authenticated;

create or replace function backpack.require_coordinator() returns uuid
language plpgsql stable security definer set search_path='' as $$
begin
 if not (public.project_roles()->>'backpack_coordinator')::boolean then
   raise exception 'Administrator and backpack coordinator roles required' using errcode='42501';
 end if;
 return auth.uid();
end $$;
revoke all on function backpack.require_coordinator() from public,anon,authenticated,service_role;
drop table backpack.coordinators;
commit;
