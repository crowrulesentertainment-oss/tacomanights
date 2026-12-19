-- Allow approved production producers and administrators to review the team-wide assignment register.
-- This grants read-only visibility; assignment creation and management policies remain unchanged.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.tn_can_view_production_roster()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.tn_production_profiles p
    where p.id = (select auth.uid())
      and p.role in ('producer', 'admin')
  );
$$;

revoke all on function private.tn_can_view_production_roster() from public;
grant execute on function private.tn_can_view_production_roster() to authenticated;

drop policy if exists "production profiles self or admin read" on public.tn_production_profiles;
create policy "production profiles self or production managers read"
on public.tn_production_profiles
for select
to authenticated
using (
  id = (select auth.uid())
  or private.tn_can_view_production_roster()
);

drop policy if exists "production assignments owner or admin read" on public.tn_production_assignments;
create policy "production assignments owner or production managers read"
on public.tn_production_assignments
for select
to authenticated
using (
  assignee_id = (select auth.uid())
  or private.tn_can_view_production_roster()
);
