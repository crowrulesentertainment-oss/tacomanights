-- Community 23.0: reduce overlapping RLS policies and index portal foreign keys
drop policy if exists "partner opportunities public published read" on public.tn_partner_volunteer_opportunities;
create policy "partner opportunities public published read" on public.tn_partner_volunteer_opportunities
for select to anon using (status='published');
drop policy if exists "partner opportunities member read own org" on public.tn_partner_volunteer_opportunities;
create policy "partner opportunities member read own org" on public.tn_partner_volunteer_opportunities
for select to authenticated using (
 status='published' or tn_is_staff() or exists(
  select 1 from public.tn_partner_members m
  where m.organization_id=tn_partner_volunteer_opportunities.organization_id
    and m.user_id=(select auth.uid()) and m.status='active'
 )
);

drop policy if exists "partner impact metrics member update draft" on public.tn_partner_impact_metrics;
drop policy if exists "partner impact metrics staff review" on public.tn_partner_impact_metrics;
create policy "partner impact metrics authorized update" on public.tn_partner_impact_metrics
for update to authenticated using (
 tn_is_staff() or (
  reported_by=(select auth.uid()) and status in ('draft','rejected')
  and exists(select 1 from public.tn_partner_members m
   where m.organization_id=tn_partner_impact_metrics.organization_id
    and m.user_id=(select auth.uid()) and m.status='active'
    and m.member_role in ('primary_contact','administrator','manager'))
 )
) with check (
 tn_is_staff() or (
  reported_by=(select auth.uid()) and status in ('draft','submitted','rejected')
  and exists(select 1 from public.tn_partner_members m
   where m.organization_id=tn_partner_impact_metrics.organization_id
    and m.user_id=(select auth.uid()) and m.status='active'
    and m.member_role in ('primary_contact','administrator','manager'))
 )
);

create index if not exists tn_partner_volunteer_opportunities_org_idx on public.tn_partner_volunteer_opportunities(organization_id);
create index if not exists tn_partner_volunteer_opportunities_initiative_idx on public.tn_partner_volunteer_opportunities(initiative_id);
create index if not exists tn_partner_volunteer_opportunities_created_by_idx on public.tn_partner_volunteer_opportunities(created_by);
create index if not exists tn_partner_volunteer_applications_volunteer_idx on public.tn_partner_volunteer_applications(volunteer_user_id);
create index if not exists tn_partner_volunteer_applications_reviewed_by_idx on public.tn_partner_volunteer_applications(reviewed_by);
create index if not exists tn_partner_impact_metrics_initiative_idx on public.tn_partner_impact_metrics(initiative_id);
create index if not exists tn_partner_impact_metrics_reported_by_idx on public.tn_partner_impact_metrics(reported_by);
create index if not exists tn_partner_impact_metrics_reviewed_by_idx on public.tn_partner_impact_metrics(reviewed_by);