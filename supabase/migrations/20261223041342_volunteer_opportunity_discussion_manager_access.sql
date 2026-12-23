drop policy if exists volunteer_signups_read on public.volunteer_signups;
create policy volunteer_signups_read
on public.volunteer_signups for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.volunteer_opportunities o
    where o.id = opportunity_id
      and (
        o.created_by = (select auth.uid())
        or (o.organization_id is not null and private.is_org_manager(o.organization_id))
      )
  )
  or exists (
    select 1 from public.member_profiles p
    where p.user_id = (select auth.uid())
      and p.role = any (array['admin','moderator'])
  )
);
drop policy if exists volunteer_signups_manager_update on public.volunteer_signups;
create policy volunteer_signups_manager_update
on public.volunteer_signups for update to authenticated
using (
  exists (
    select 1 from public.volunteer_opportunities o
    where o.id = opportunity_id
      and (
        o.created_by = (select auth.uid())
        or (o.organization_id is not null and private.is_org_manager(o.organization_id))
      )
  )
  or exists (
    select 1 from public.member_profiles p
    where p.user_id = (select auth.uid())
      and p.role = any (array['admin','moderator'])
  )
)
with check (
  exists (
    select 1 from public.volunteer_opportunities o
    where o.id = opportunity_id
      and (
        o.created_by = (select auth.uid())
        or (o.organization_id is not null and private.is_org_manager(o.organization_id))
      )
  )
  or exists (
    select 1 from public.member_profiles p
    where p.user_id = (select auth.uid())
      and p.role = any (array['admin','moderator'])
  )
);