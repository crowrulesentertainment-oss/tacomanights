create or replace function public.tn_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.tn_memberships m
    where m.user_id = (select auth.uid())
      and m.status = 'active'
      and m.role = 'administrator'
  );
$$;

revoke all on function public.tn_is_admin() from public, anon;
grant execute on function public.tn_is_admin() to authenticated;

drop policy if exists "tn memberships admin manage" on public.tn_memberships;
create policy "tn memberships admin manage"
on public.tn_memberships
for update
to authenticated
using ((select public.tn_is_admin()))
with check ((select public.tn_is_admin()));

create or replace function private.guard_tn_membership_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  active_admins integer;
begin
  if old.role = 'administrator'
     and old.status = 'active'
     and (new.role <> 'administrator' or new.status <> 'active') then
    if old.user_id = (select auth.uid()) then
      raise exception 'The main administrator cannot deactivate or demote their own account.';
    end if;

    select count(*) into active_admins
    from public.tn_memberships m
    where m.role = 'administrator'
      and m.status = 'active'
      and m.user_id <> old.user_id;

    if active_admins < 1 then
      raise exception 'At least one active administrator must remain.';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists tn_memberships_guard_admin on public.tn_memberships;
create trigger tn_memberships_guard_admin
before update on public.tn_memberships
for each row execute function private.guard_tn_membership_admin();

comment on function public.tn_is_admin() is 'Returns true only for the signed-in active Tacoma Nights administrator membership.';