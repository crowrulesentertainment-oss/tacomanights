-- Partner-linked manual service hours require the volunteer's accepted application for that opportunity.
drop policy if exists "Volunteers submit own service hours" on public.community_volunteer_service_hours;
create policy "Volunteers submit own service hours" on public.community_volunteer_service_hours for insert to authenticated with check (
 (select auth.uid())=user_id and status='pending' and reviewed_by is null and reviewed_at is null
 and ((partner_volunteer_opportunity_id is null and organization_id is null)
  or (partner_volunteer_opportunity_id is not null and organization_id is not null
   and exists(select 1 from public.tn_partner_volunteer_applications a join public.tn_partner_volunteer_opportunities o on o.id=a.opportunity_id
   where a.opportunity_id=community_volunteer_service_hours.partner_volunteer_opportunity_id and a.volunteer_user_id=(select auth.uid())
   and a.status='accepted' and o.organization_id=community_volunteer_service_hours.organization_id)))
);